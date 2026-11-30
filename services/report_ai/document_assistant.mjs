// MyHealth AI and an attached document: an AI summary and answers about
// what the document says, from text with personal identifiers removed.
//
//   POST /v1/assistant/document/summarize {text, lang?, sourceChars?, extractionComplete?}
//   POST /v1/assistant/document/ask       {text, question, history?}
//
// The app reads the file on the device and removes identifiers before
// sending; this module removes them again (labelled identity lines —
// patient name, CPR/ID, date of birth, age, address, phone, email, the
// clinicians' names — plus any email, phone, long number, date, link or
// self-stated name anywhere). Only that text reaches the provider.
// Removing names alone does not make a medical document anonymous, so the
// app tells the patient what was sent.
//
// The answers come from summarizeDocument / answerQuestion (assistant.mjs):
// medical questions get the fixed refusal before the provider, numbers must
// appear in the document, quotes must be verbatim, and added interpretation
// is removed. Original files never leave the device.

import { InvalidReplyError, LIMITS, answerQuestion, summarizeDocument } from './assistant.mjs';
import { redactPersonal } from './assistant_guard.mjs';
import { CHAT_LIMITS } from '../shared_api/ai.mjs';

const ID_LABELS = [
  'patient', 'patient name', 'name', 'full name', 'surname', 'first name', 'last name', 'cpr', 'cpr no', 'cpr number',
  'id', 'id no', 'id number', 'national id', 'passport', 'passport no', 'mrn', 'file no', 'file number',
  'record no', 'record number', 'patient id', 'dob', 'd.o.b', 'date of birth', 'birth date', 'age', 'sex', 'gender',
  'address', 'phone', 'mobile', 'tel', 'telephone', 'email', 'e-mail', 'nationality', 'doctor', 'physician',
  'consultant', 'clinician', 'referring doctor', 'signed by', 'issued by', 'employer', 'company',
  'الاسم', 'اسم المريض', 'المريض', 'الرقم الشخصي', 'رقم الهوية', 'الهوية', 'رقم الملف', 'تاريخ الميلاد', 'العمر',
  'الجنس', 'العنوان', 'الهاتف', 'الجوال', 'رقم الهاتف', 'البريد', 'البريد الإلكتروني', 'الجنسية', 'الطبيب',
  'الطبيب المعالج', 'جهة العمل',
];
const escape = s => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
// "Patient Name: Ali Hasan" → "Patient Name: [removed]" (the label stays so
// the document still reads sensibly).
const ID_LINE = new RegExp(`^(\\s*(?:${ID_LABELS.map(escape).join('|')})\\.?\\s*[:：\\-–]\\s*)(.+)$`, 'gimu');

// The same identifiers written without a colon, at a line start or after a
// "·" / "•" / "|" / ";" separator in the clinic PDF's patient strip.
const INLINE_LABELS = [
  'patient id', 'id', 'cpr', 'dob', 'date of birth', 'born', 'age', 'mrn', 'verification code', 'licence no', 'license no',
  'licence', 'license', 'issued by', 'signed by', 'clinician', 'doctor', 'physician', 'consultant', 'blood type',
  'document reference', 'reference', 'document id',
  'الرقم', 'الرقم الشخصي', 'تاريخ الميلاد', 'العمر', 'رمز التحقق', 'رقم الترخيص', 'صادرة عن', 'الطبيب', 'فصيلة الدم',
  'المرجع', 'مرجع المستند', 'معرّف المستند',
];
const INLINE = new RegExp(`(^[ \\t]*|[·•|;][ \\t]*)(${INLINE_LABELS.map(escape).join('|')})(?![ \\t]+(?:(?:notes|summary)[ \\t]*$|ranges?\\b|intervals?\\b))\\.?[ \\t:：]+(?![ \\t:：])([^·•|;\\r\\n]+)`, 'gimu');

// The PDF extractor can place these values on the line after their labels.
const SPLIT_FIELD = /^([ \t]*(?:PATIENT|المريض|(?:Licen[cs]e no\.?|Verification code|رقم الترخيص|رمز التحقق)[ \t:：]*)[ \t]*\r?\n)[^\r\n]+/gmu;
const NO_ALLERGIES = /^[ \t]*(?:No known allergies recorded\.?|لا توجد حساسية مسجلة\.?)[ \t]*$/gimu;

// A patient's profile printed on a clinic document (conditions, current
// medicines, allergies) is not what the document is about. The block runs
// on over wrapped lines until a blank line or the next ALL-CAPS heading.
const PROFILE_LABELS = ['conditions', 'current medications', 'allergies', 'known allergies'];
const PROFILE_VARIANTS = PROFILE_LABELS.flatMap(l => [l, l.toUpperCase(), l[0].toUpperCase() + l.slice(1)])
  .concat(['الحالات المزمنة', 'الحالات', 'الأمراض المزمنة', 'الأدوية الحالية', 'الحساسية'])
  .map(escape).join('|');
const PROFILE_END = `[ \\t]*(?:${PROFILE_VARIANTS}|عن هذه الوثيقة|Reason|From|To \\(inclusive\\)|Total|Reference|Issued by|Verification code)(?=[ \\t:：]|\\r?$)`;
const PROFILE_BLOCK = new RegExp(
  `^([ \\t]*(?:${PROFILE_VARIANTS})(?:[ \\t:：]+|[ \\t]*\\r?\\n(?!${PROFILE_END})))(?![ \\t:：])[^\\r\\n]+(?:\\r?\\n(?![ \\t]*\\r?$|${PROFILE_END}|[\\p{Lu}\\d &/]{4,}\\r?$)[^\\r\\n]+)*`,
  'gmu',
);

// Identifier-shaped tokens: UUIDs, snake_case IDs, verification codes and licence numbers.
const ID_TOKENS = [
  /\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b/gi,
  /\b[A-Za-z]+_[A-Za-z0-9_-]*\d[A-Za-z0-9_-]*\b/g,
  /\b[A-Z0-9]{4,}-[A-Z0-9]{4,}\b/g,
  /\b(?=[A-Z0-9]*\d)(?=[A-Z0-9]*[A-Z])[A-Z0-9]{8,}\b/g,
  /\b[A-Z]{1,4}-\d{3,}\b/g,
];
const DOCTOR = /\b(Dr|Doctor)\.?[ \t]+\p{Lu}[\p{L}'-]+(?:[ \t]+\p{Lu}[\p{L}'-]+){0,2}/gu;

/** [text] with identity lines and any identifiers removed. */
export function redactDocument(text) {
  let out = String(text)
    .replace(ID_LINE, '$1[removed]')
    .replace(SPLIT_FIELD, '$1[removed]')
    .replace(NO_ALLERGIES, '[removed]')
    .replace(PROFILE_BLOCK, '$1[removed]')
    .replace(INLINE, '$1$2 [removed]')
    .replace(DOCTOR, '$1 [name]');
  for (const pattern of ID_TOKENS) out = out.replace(pattern, '[id]');
  out = redactPersonal(out).text;
  return { text: out, redacted: out !== String(text) };
}

function onlyFields(body, allowed) {
  if (!body || typeof body !== 'object' || Array.isArray(body) || Object.keys(body).some(k => !allowed.includes(k))) {
    throw new Error('Invalid request.');
  }
}

/**
 * Runs [work] with the provider; when JSON mode returns nothing usable, once
 * more without JSON mode (the parser accepts JSON inside plain text).
 */
async function withJsonFallback(provider, work, onFailure) {
  try {
    return await work(provider);
  } catch (error) {
    const unusable = error instanceof InvalidReplyError || /returned no answer/.test(error?.message ?? '');
    if (!unusable) throw error;
    onFailure?.(error);
    return work(args => provider({ ...args, json: false }));
  }
}

/** An AI summary of the redacted document; null without a provider. */
export async function summarizeRedacted(provider, body, { signal, onFailure } = {}) {
  onlyFields(body, ['text', 'lang', 'sourceChars', 'extractionComplete']);
  if (typeof body.text !== 'string' || !body.text.trim() || body.text.length > LIMITS.summaryTextChars) {
    throw new Error('Invalid document text.');
  }
  if (body.lang !== undefined && !['en', 'ar'].includes(body.lang)) throw new Error('Invalid language.');
  if (typeof provider !== 'function') return null;
  const { text } = redactDocument(body.text);
  const summary = await withJsonFallback(provider, p => summarizeDocument(p, {
    text,
    lang: body.lang ?? 'en',
    sourceChars: Number.isInteger(body.sourceChars) ? body.sourceChars : undefined,
    extractionComplete: body.extractionComplete,
  }, { signal }), onFailure);
  return { ...summary, redacted: true, source: 'deepseek' };
}

/** An answer about what the redacted document says; null without a provider. */
export async function askRedacted(provider, body, { signal, onFailure } = {}) {
  onlyFields(body, ['text', 'question', 'history']);
  if (typeof body.text !== 'string' || body.text.length > CHAT_LIMITS.maxTextChars) throw new Error('Invalid report text.');
  if (typeof body.question !== 'string' || body.question.length > CHAT_LIMITS.maxQuestionChars) throw new Error('Invalid question.');
  const history = Array.isArray(body.history)
    ? body.history.map(t => (t && typeof t === 'object' && typeof t.text === 'string' ? { ...t, text: redactPersonal(t.text).text } : t))
    : body.history;
  const request = {
    text: redactDocument(body.text).text,
    question: redactPersonal(body.question).text,
    history,
  };
  // The medical gate runs inside answerQuestion before the provider; a
  // missing provider returns null there.
  const answer = await withJsonFallback(provider, p => answerQuestion(p, request, { signal }), onFailure);
  return answer === null ? null : { ...answer, redacted: true, source: answer.refusal || answer.emergency ? 'local' : 'deepseek' };
}
