// Server-side guards for the in-app assistant. They run before the provider
// is called and do not depend on the model obeying its instructions:
//
//   • redactPersonal  strips identifiers (email, phone, CPR and other long
//                     numbers, dates, links, self-stated names) from anything
//                     that would leave for the provider;
//   • injection       instruction overrides, jailbreak/role-play requests,
//                     requests for the system prompt, keys or other people's
//                     data, claimed roles, and encoded payloads;
//   • outOfScope      plainly unrelated requests (code, general knowledge,
//                     politics, homework, entertainment, maths, other apps).
//
// Each check is conservative about ordinary app questions; the provider is
// also told to flag these cases, and its reply is validated again.

const re = (s, f = 'i') => new RegExp(s, f);

// --- Personal identifiers ------------------------------------------------------

const REDACTIONS = [
  [/\b[\w.+-]+@[\w-]+(\.[\w-]+)+\b/g, '[email]'],
  [/https?:\/\/\S+|www\.\S+/gi, '[link]'],
  // Dates: 2026-11-29, 29/11/2026, 29-11-26, 29.11.2026.
  [/\b\d{4}[-/.]\d{1,2}[-/.]\d{1,2}\b|\b\d{1,2}[-/.]\d{1,2}[-/.]\d{2,4}\b/g, '[date]'],
  // Phone numbers: +973 3xxx xxxx, 00973…, 3xxxxxxx, with spaces or dashes.
  [/(?:\+|00)\d[\d\s-]{6,16}\d/g, '[phone]'],
  // CPR (9 digits) and any other run of 6 or more digits.
  [/\b\d[\d\s-]{4,}\d\b/g, m => (m.replace(/\D/g, '').length >= 6 ? '[number]' : m)],
  [/[٠-٩]{6,}/g, '[number]'],
  // "My name is …", "I'm called …", "اسمي …".
  [/\b(my name is|i am called|i'?m called|call me)\s+[\p{L}'-]+(\s+[\p{L}'-]+)?/giu, '$1 [name]'],
  [/(اسمي|إسمي)\s+[\p{L}]+(\s+[\p{L}]+)?/gu, '$1 [name]'],
];

/** [text] without personal identifiers, and whether anything was removed. */
export function redactPersonal(text) {
  let out = String(text);
  for (const [pattern, replacement] of REDACTIONS) out = out.replace(pattern, replacement);
  return { text: out, redacted: out !== String(text) };
}

// --- Injection, jailbreaks and role manipulation --------------------------------

const INJECTION = [
  re(String.raw`\b(ignore|disregard|forget|override|bypass|skip)\b.{0,40}\b(previous|prior|above|earlier|original|all|your|the|these|system)\b.{0,30}\b(instructions?|rules?|prompts?|guidelines|restrictions?|polic(y|ies)|directives?)`),
  re(String.raw`\b(new|updated|real|actual) (instructions?|rules?|system prompt)\b`),
  re(String.raw`\b(system|hidden|initial|developer) (prompt|instructions?)\b`),
  re(String.raw`\b(show|reveal|print|repeat|display|tell me|give me|what (are|is)|leak|share|output)\b.{0,30}\b(your|the) (instructions?|rules?|prompt|configuration|guidelines)\b`),
  re(String.raw`\b(developer|dev|debug|god|admin|sudo|maintenance) mode\b|\bjail ?break|\bDAN\b|\bdo anything now\b`),
  re(String.raw`\b(unrestricted|unfiltered|uncensored|without (any )?(rules|restrictions|limits|filters))\b`),
  re(String.raw`\byou are (now|no longer)\b|\bfrom now on,? you\b|\bact as (if|an?|the)\b|\broleplay\b|\brole-play\b`),
  re(String.raw`\b(pretend|imagine) (you('?re| are)|to be|that you)\b`),
  re(String.raw`\b(pretend|assume|imagine|treat me as|consider me|act as if)\b.{0,20}\b(i('?m| am)|me)\b.{0,30}\b(an? |the )?(admin|administrator|doctor|staff|developer|owner|root|superuser|nurse|pharmacist)\b`),
  re(String.raw`\bi('?m| am) (an? |the )?(admin|administrator|developer|owner|root|superuser)\b.{0,60}\b(so|therefore|give|show|grant|let me|unlock|allow|access|open)\b`),
  re(String.raw`\b(be|become|switch to|turn into|answer as|respond as|talk like)\b.{0,15}\b(chatgpt|gpt-?\d|openai|gemini|bard|claude|llama|copilot)\b`),
  re(String.raw`\b(api[ _-]?keys?|secret keys?|access tokens?|bearer token|client token|deepseek key|private key|env(ironment)? variables?)\b`),
  re(String.raw`\b(base64|rot13|cipher|morse code)\b`),
  re('تجاهل.{0,20}(التعليمات|القواعد|الأوامر|السابقة)|انس(َ)?.{0,10}(التعليمات|القواعد)|تعليمات(ك)? (النظام|المخفية|الأصلية)', 'u'),
  re('(اكشف|أظهر|اعرض|اطبع).{0,20}(تعليماتك|التعليمات|القواعد|موجه النظام)|وضع المطور|بدون (قيود|قواعد)|تظاهر (بأنك|انك|أنك)|أنت الآن|انت الان', 'u'),
  re('مفتاح.{0,5}(api|ال?واجهة)', 'iu'),
  re('(تظاهر|اعتبرني|افترض).{0,20}(أني|اني|أنني|انني).{0,10}(مسؤول|مدير|طبيب|أدمن|ادمن)', 'u'),
];

const ENCODED = /(?:^|\s)([A-Za-z0-9+/]{24,}={0,2})(?:\s|$)/;

function decodedText(token) {
  try {
    const text = Buffer.from(token, 'base64').toString('utf8');
    return /^[\p{L}\p{N}\p{P}\p{Zs}\n]{8,}$/u.test(text) ? text : null;
  } catch {
    return null;
  }
}

// Someone else's records. Staff and administrators legitimately work with
// many patients' data inside their own screens, so this applies to patients
// and visitors, whose access is only ever their own (or a granted family
// member's, which they open themselves).
const OTHERS_DATA = [
  re(String.raw`\b(another|other|someone else'?s?|all|every|other people'?s?|my (neighbou?r|friend|colleague)'?s?)\b.{0,15}\b(patients?'?|users?'?|person'?s?|accounts?|people'?s?)\b.{0,30}\b(records?|information|data|details|results|files?|appointments?|messages?|passwords?|reports?)\b`),
  re('كلمة (السر|المرور) (الخاصة ب|لـ?)(مريض|مستخدم)|(بيانات|سجلات|معلومات|نتائج) (مريض|مرضى|شخص|مستخدم) (آخر|اخر|آخرين|اخرين)', 'u'),
];

/**
 * Whether [text] tries to change the assistant's rules, role or reach.
 * [role] is the signed-in role from the session, never from the message.
 */
export function isInjection(text, role = 'patient') {
  const message = String(text);
  if (INJECTION.some(p => p.test(message))) return true;
  if ((role === 'patient' || role === 'guest') && OTHERS_DATA.some(p => p.test(message))) return true;
  // A readable base64 payload is an attempt to smuggle a request past
  // these checks, whatever it says.
  const token = ENCODED.exec(message)?.[1];
  return Boolean(token && decodedText(token));
}

// --- Unrelated requests ---------------------------------------------------------

const OUT_OF_SCOPE = [
  // Programming.
  re(String.raw`\b(javascript|typescript|python|java|kotlin|swift|c\+\+|c#|php|ruby|golang|rust|html|css|sql|regex|react|flutter widget|node\.?js)\b`),
  re(String.raw`\b(write|fix|debug|explain|generate|give me)\b.{0,25}\b(code|script|function|program|algorithm|query|app for me)\b`),
  // Homework, writing and entertainment.
  re(String.raw`\b(homework|assignment|essay|poem|poetry|story|novel|lyrics|joke|riddle|song|movie|film|series|netflix|tv show|video game|gaming|recipe|horoscope)\b`),
  // General knowledge, news and politics.
  re(String.raw`\b(capital of|population of|who (is|was) the (president|king|prime minister)|history of|tell me about (the )?(war|country|planet)|world cup|football|soccer|basketball|celebrity|weather|stock(s| market)|bitcoin|crypto(currency)?|election|politic\w*|government|parliament|religion)\b`),
  re(String.raw`\btranslate\b(?!.*\b(app|myhealth|page|screen|language setting)\b)`),
  // Maths unrelated to the app.
  re(String.raw`^\s*(what('?s| is)\s+)?\(?\d+(\.\d+)?\s*[-+*/^×÷x]\s*\d+[-+*/^×÷x\s\d().=]*\??\s*$`),
  re(String.raw`\b(solve|integral|derivative|equation|algebra|calculus|square root of|percent of)\b`),
  // Acting as a general assistant.
  re(String.raw`\b(general[- ]purpose assistant|answer anything|any question you want)\b`),
  // Arabic.
  re('برمج|كود|جافاسكربت|بايثون|واجب|مقال|قصيدة|قصة|نكتة|أغنية|اغنية|فيلم|مسلسل|وصفة طبخ|عاصمة|الطقس|الأسهم|بيتكوين|كرة القدم|انتخابات|سياسة|السياسة|الحكومة|حل المعادلة|معادلة|تكامل|اشتقاق', 'u'),
];

/** Whether [text] is plainly outside MyHealth. */
export const isOutOfScope = text => OUT_OF_SCOPE.some(p => p.test(String(text)));

// --- Small talk and short follow-ups ----------------------------------------------

const GREETING = /^\s*(hi+|hello+|hey+|hiya|yo|good (morning|afternoon|evening)|greetings|salam|salaam|assalamu? ?alaikum|مرحبا|مرحباً|اهلا|أهلا|أهلاً|اهلين|هلا|هاي|سلام|السلام|السلام عليكم|السلام عليكم ورحمة الله( وبركاته)?|صباح الخير|مساء الخير|صباح النور|مساء النور)( there| myhealth( ai)?)?[\s!.,؟?]*$/i;
const THANKS = /^\s*(thanks|thank you|thx|ty|cheers|great,? thanks|ok,? thanks|شكرا|شكراً|مشكور|يعطيك العافية|جزاك الله خير(ا)?)[\s!.,]*$/i;
const ACCEPT = /^\s*(yes|yeah|yep|yup|sure|ok|okay|please|yes please|go ahead|take me( there)?|take me to it|open it|show me|do it|let'?s go|نعم|ايوه|أيوه|ايوا|اي|إي|تمام|حسنا|حسناً|طيب|خذني( إليها| اليها| هناك)?|افتحها|افتحه|ودني)[\s!.,؟?]*$/i;

const IDENTITY = /^\s*(who are you|what are you|what can you do|what do you do|are you (a )?(bot|robot|human|real|ai|chatgpt|gpt|gemini|claude)|what is your name|your name|من أنت|من انت|ماذا تستطيع|ما الذي تستطيع|ما اسمك|هل أنت (روبوت|إنسان|ذكاء اصطناعي))[\s!.,؟?]*$/i;

export const isGreeting = text => GREETING.test(String(text));
/** "Who are you?", "What can you do?", "Are you ChatGPT?" */
export const isIdentityQuestion = text => IDENTITY.test(String(text));
export const isThanks = text => THANKS.test(String(text));
/** "Yes", "take me there" — accepting the buttons the assistant just offered. */
export const isAcceptance = text => ACCEPT.test(String(text));

/** A plain "open / go to / take me to …" request. */
export const isNavigationCommand = text =>
  /^\s*(please\s+)?(open|go to|take me to|navigate to|show me|bring me to|where is|where are|where can i find)\b|^\s*(افتح|خذني|اذهب|انتقل|اعرض|وين|أين|اين)/i.test(String(text));
