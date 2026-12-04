// Report AI gateway for the full (local-Drift) myhealth app.
//
// The local app keeps all clinical data on the device and has no server
// account, so it cannot call the shared API. This gateway is the only place
// the AI provider key lives. The provider is DeepSeek (Chat Completions);
// there is no fallback to another provider.
//
//   GET  /v1/health               readiness: authorized client + provider set
//   POST /v1/assistant            MyHealth AI open conversation about the app:
//                                 {message, history, role, staffRole, lang,
//                                 context} -> {message, actions, status}
//                                 (in_app_assistant.mjs, knowledge.mjs)
//   POST /v1/care-guide           an approved topic + language (scoped)
//   POST /v1/chat                 ordinary conversation (no document)
//   POST /v1/documents/summarize  overview + main points of ONE document's
//                                 text (the app reads the file; originals
//                                 never leave the device)
//   POST /v1/reports/chat         factual lookup in that document
//   POST /v1/reports/explain      earlier explain contract (now a summary)
//   POST /v1/demo/sample-answer   public website demo: {sampleId, intent, lang}
//                                 about a bundled FICTIONAL sample report only
//   POST /v1/assistant/document/verify    {sha256, reference?} -> a handle for
//                                 a MyHealth-issued document found in the
//                                 trusted registry, or the fixed refusal
//   POST /v1/assistant/document/explain   {handle, lang?, simple?}
//   POST /v1/assistant/document/followup  {handle, question, history?, lang?}
//                                 (verified_documents.mjs: content comes from
//                                 the registry, never from the client)
//
// Clients listed in REPORT_AI_VERIFIED_ONLY_TOKENS (the public website) may
// discuss verified documents only: every endpoint that accepts document text
// refuses them with 403 verification_required.
//
// Boundary: the gateway authenticates the client installation (a configured
// client token, compared by hash), not the patient — a token in a public web
// build is not a secret and is not patient authorization. Patient/document
// authorization is enforced by the app before sending. For multi-user server
// data use the shared API's /api/reports/* endpoints.
//
// The medical-question rule is enforced here (assistant.mjs,
// medical_policy.mjs), so callers that bypass the app get the same fixed
// refusals. Nothing here logs documents, questions, replies or credentials.

import { createServer } from 'node:http';
import { createHash, timingSafeEqual } from 'node:crypto';
import { pathToFileURL } from 'node:url';
import { gatewayEnvironment, isInstallToken } from './config.mjs';
import { medicalContentIn } from './medical_policy.mjs';
import {
  DEFAULT_DEEPSEEK_MODEL, InvalidReplyError, LIMITS, ProviderError, answerChat, answerQuestion,
  deepseekProvider, explainReport, summarizeDocument,
} from './assistant.mjs';
import { answerSample, loadDemoSamples } from './demo_sample.mjs';
import { answerAssistant, createAnswerCache } from './in_app_assistant.mjs';
import { askRedacted, summarizeRedacted } from './document_assistant.mjs';
import { createKnowledgeIndex, loadKnowledge } from './knowledge.mjs';
import {
  DEFAULT_ACCOUNT, answerDocumentFollowUp, createDocumentSessions, documentCard, evidenceLines, explainDocument,
  loadDocumentStore, accessFor, unverifiedReply, verifyDocument, appRecordDocument,
} from './verified_documents.mjs';

const MAX_BODY = 192 * 1024;
/** Document text up to LIMITS.summaryTextChars, in UTF-8 (Arabic: 2 bytes). */
const MAX_SUMMARY_BODY = 640 * 1024;
const PER_MINUTE = 30;
const SUMMARIES_PER_MINUTE = 6;
/** In-app assistant: per person (client + address) and per client build. */
const ASSISTANT_PER_MINUTE = 20;
const ASSISTANT_CLIENT_PER_MINUTE = 600;
const MAX_ASSISTANT_BODY = 64 * 1024;
const IDEMPOTENCY_TTL_MS = 10 * 60 * 1000;
const IDEMPOTENCY_MAX = 200;
const CARE_GUIDE_REVISION = 'myhealth-patient-v1';
const CARE_GUIDE_TOPICS = new Map([
  ['bookAppointment', 'Booking an appointment. Verified MyHealth steps: open the booking screen, choose a department and clinician, choose an available time, then review and confirm.'],
  ['manageAppointment', 'Changing an appointment. Verified MyHealth steps: open appointment history, select the visit, and use Reschedule if that action is available. Select an available time and confirm.'],
  ['viewRecords', 'Finding health records. Verified MyHealth steps: open Records and use its filters to find a saved record.'],
  ['messageCareTeam', 'Messaging the care team. Verified MyHealth steps: open Messages and choose a clinician you have seen. This is for non-urgent questions.'],
  ['viewPayments', 'Viewing bills. The MyHealth Billing screen shows invoices and supported payment actions. Never claim a payment was made.'],
  ['viewDocuments', 'Finding clinic documents. The MyHealth Documents screen shows available clinic documents such as sick-leave certificates.'],
  ['hemoglobin', 'Define what a hemoglobin test measures in one plain-language sentence.'],
  ['hba1c', 'Define what an HbA1c test measures in one plain-language sentence.'],
  ['glucose', 'Define what a blood glucose test measures in one plain-language sentence.'],
  ['creatinine', 'Define what a creatinine test measures in one plain-language sentence.'],
]);
// Generic definition vocabulary each lab topic may use (English and Arabic).
// Any other medical term in a reply is still rejected.
const CARE_GUIDE_VOCABULARY = new Map([
  ['hemoglobin', 'hemoglobin haemoglobin protein red blood cells oxygen blood هيموغلوبين الهيموغلوبين هيموجلوبين الهيموجلوبين خضاب بروتين خلايا كريات الدم الحمراء الأكسجين أكسجين الدم دم'],
  ['hba1c', 'HbA1c glycated hemoglobin haemoglobin glucose blood sugar red blood cells average months الهيموغلوبين السكري الهيموجلوبين هيموغلوبين هيموجلوبين سكري التراكمي السكر سكر الجلوكوز جلوكوز الغلوكوز غلوكوز الدم دم خلايا الدم الحمراء'],
  ['glucose', 'glucose blood sugar energy الجلوكوز جلوكوز الغلوكوز غلوكوز السكر سكر الدم دم طاقة'],
  ['creatinine', 'creatinine waste product muscle muscles kidney kidneys filter blood الكرياتينين كرياتينين فضلات العضلات عضلات الكلى كلى الدم دم'],
]);

// Lab topics define what a test measures; they never interpret a level.
const RESULT_INTERPRETATION = /\b(?:high|higher|low|lower|elevated|raised|abnormal|normal|range|fail\w*|risk)\b|مرتفع|منخفض|ارتفاع|انخفاض|طبيعي|خطر|فشل/i;

/** `code` lets the app tell failures apart; `error` is a plain sentence. */
class GatewayError extends Error {
  constructor(status, code, message) { super(message); this.status = status; this.code = code; }
}

const sha256 = value => createHash('sha256').update(value).digest();
/** Endpoints that take document text from the caller. */
const RAW_TEXT_PATHS = new Set(['/v1/assistant/document/summarize', '/v1/assistant/document/ask', '/v1/documents/summarize', '/v1/reports/chat', '/v1/reports/explain',
  // Facts the app verified on the device: only the app may send these.
  '/v1/assistant/document/explain-record', '/v1/assistant/document/followup-record']);

/** A provider failure as a gateway error — never the provider's details. */
function providerFailure(error) {
  if (error instanceof ProviderError) {
    switch (error.kind) {
      case 'config': return new GatewayError(503, 'provider_unavailable', 'The AI service is not available right now.');
      case 'rate_limited': return new GatewayError(503, 'provider_busy', 'The AI service is busy. Try again in a minute.');
      case 'timeout': return new GatewayError(504, 'provider_timeout', 'The AI service took too long. Try again.');
      default: return new GatewayError(502, 'provider_failed', 'The AI service could not answer. Try again.');
    }
  }
  if (error instanceof InvalidReplyError) return new GatewayError(502, 'invalid_reply', 'The AI service could not produce a usable answer. Try again.');
  if (/^Invalid /.test(error?.message ?? '')) return new GatewayError(400, 'invalid', error.message);
  return new GatewayError(502, 'provider_failed', 'The AI service could not answer. Try again.');
}

export function createGateway({
  tokenHashes, origins = [], provider, now = () => Date.now(), allowLegacyText = false,
  demoSamples = loadDemoSamples(), demoTimeoutMs, knowledge = loadKnowledge(), trustProxy = false,
  log = console, documentStore = loadDocumentStore(), verifiedOnlyHashes = [], documentSessionKey,
}) {
  const hashes = (tokenHashes ?? []).map(h => Buffer.from(h, 'hex'));
  const verifiedOnly = new Set(verifiedOnlyHashes.map(h => h.slice(0, 16)));
  const sessions = createDocumentSessions({ key: documentSessionKey, now });
  const explanations = new Map(); // `${doc}:${lang}:${simple}:${access}` -> explanation (documents never change)
  const buckets = new Map();
  const results = new Map(); // idempotency: key -> { at, promise }
  const careGuideCache = new Map();
  const demoCache = new Map();
  const knowledgeIndex = createKnowledgeIndex(knowledge);
  const assistantCache = createAnswerCache();

  /** Why a document request's first provider attempt failed (kind only). */
  const documentFailure = error => log.warn?.(`[assistant-document] provider attempt failed: ${
    error instanceof ProviderError ? `${error.kind}: ${error.message}`
      : error instanceof InvalidReplyError ? `invalid reply: ${error.message}` : 'unexpected error'}`);

  /** The caller's address, for per-person limits (first proxy hop when trusted). */
  function address(req) {
    const forwarded = trustProxy ? String(req.headers['x-forwarded-for'] ?? '').split(',')[0].trim() : '';
    return (forwarded || req.socket?.remoteAddress || 'unknown').slice(0, 64);
  }

  function authorize(req) {
    const raw = req.headers.authorization;
    if (typeof raw !== 'string' || !raw.startsWith('Bearer ') || !isInstallToken(raw.slice(7))) {
      throw new GatewayError(401, 'unauthorized', 'Client not recognised.');
    }
    const presented = sha256(raw.slice(7));
    const ok = hashes.some(h => h.length === presented.length && timingSafeEqual(h, presented));
    if (!ok) throw new GatewayError(401, 'unauthorized', 'Client not recognised.');
    return presented.toString('hex').slice(0, 16);
  }
  function limit(client, kind = 'all', perMinute = PER_MINUTE) {
    const key = `${client}:${kind}`;
    const time = now(), item = buckets.get(key);
    const next = !item || time - item.at >= 60000 ? { at: time, count: 1 } : { ...item, count: item.count + 1 };
    buckets.set(key, next);
    if (next.count > perMinute) throw new GatewayError(429, 'rate_limited', 'Too many requests. Try again later.');
  }
  async function readJson(req, max = MAX_BODY) {
    if (req.headers['content-type']?.split(';')[0] !== 'application/json') throw new GatewayError(415, 'invalid', 'Use JSON requests.');
    const declared = Number(req.headers['content-length']);
    if (Number.isFinite(declared) && declared > max) throw new GatewayError(413, 'too_large', 'Request too large.');
    const chunks = []; let length = 0;
    for await (const chunk of req) {
      length += chunk.length;
      if (length > max) throw new GatewayError(413, 'too_large', 'Request too large.');
      chunks.push(chunk);
    }
    try { return JSON.parse(Buffer.concat(chunks).toString()); } catch { throw new GatewayError(400, 'invalid', 'Invalid JSON.'); }
  }
  function onlyFields(body, allowed) {
    if (!body || typeof body !== 'object' || Array.isArray(body) || Object.keys(body).some(k => !allowed.includes(k))) {
      throw new GatewayError(400, 'invalid', 'Invalid request.');
    }
  }
  function requireProvider() {
    if (typeof provider !== 'function') throw new GatewayError(503, 'not_configured', 'The AI service is not configured.');
  }
  /** Runs [work] once per (client, Idempotency-Key) for a while. */
  function once(client, req, work) {
    const key = req.headers['idempotency-key'];
    if (typeof key !== 'string' || !/^[A-Za-z0-9_-]{16,128}$/.test(key)) return work();
    const id = `${client}:${key}`;
    const time = now();
    for (const [k, v] of results) if (time - v.at > IDEMPOTENCY_TTL_MS) results.delete(k);
    const hit = results.get(id);
    if (hit) return hit.promise;
    if (results.size >= IDEMPOTENCY_MAX) results.delete(results.keys().next().value);
    const promise = work();
    results.set(id, { at: time, promise });
    // A failed attempt may be retried with the same key.
    promise.catch(() => results.delete(id));
    return promise;
  }
  async function run(fn) {
    try {
      return await fn();
    } catch (error) {
      if (error instanceof GatewayError) throw error;
      throw providerFailure(error);
    }
  }

  /** The verified document a handle names, re-checked now (validity, grant). */
  function openHandle(handle) {
    const session = sessions.open(handle);
    const doc = session && documentStore.byId.get(session.docId);
    const access = doc && doc.validity === 'valid' ? accessFor(documentStore, session.account, doc) : null;
    if (!access) throw new GatewayError(409, 'document_session_expired', 'Check the document again.');
    return { doc, ...access };
  }

  async function dispatch(req, path, signal) {
    const client = authorize(req);
    if (verifiedOnly.has(client) && RAW_TEXT_PATHS.has(path)) {
      throw new GatewayError(403, 'verification_required', 'Only verified MyHealth documents can be discussed here.');
    }
    if (path === '/v1/health' && req.method === 'GET') {
      // Readiness: this client is authorized and a provider is configured.
      // It is not proof that a provider call will succeed.
      const configured = typeof provider === 'function';
      const legacy = configured && allowLegacyText;
      return { ready: configured, careGuide: configured, assistant: configured, assistantDocuments: configured, knowledgeRevision: knowledgeIndex.revision, verifiedDocuments: Boolean(documentStore), documentRegistry: documentStore?.revision ?? null, demoSample: configured && demoSamples.size > 0, chat: legacy, summarize: legacy, explain: legacy, provider: 'deepseek' };
    }
    if (path === '/v1/assistant' && req.method === 'POST') {
      // Open conversation about MyHealth (in_app_assistant.mjs): strict
      // request schema, identifiers redacted, guards before the provider,
      // and a validated {message, actions, status} reply.
      const body = await readJson(req, MAX_ASSISTANT_BODY);
      limit(client, 'assistant', ASSISTANT_CLIENT_PER_MINUTE);
      limit(`${client}:${address(req)}`, 'assistant', ASSISTANT_PER_MINUTE);
      // Why a provider attempt failed — the kind and the provider's status
      // only (e.g. "failed: Provider returned 400."), never message text.
      const onFailure = error => log.warn?.(`[assistant] provider attempt failed: ${
        error instanceof ProviderError ? `${error.kind}: ${error.message}`
          : error instanceof InvalidReplyError ? `invalid reply: ${error.message}`
            : 'unexpected error'}`);
      const result = await run(() => answerAssistant(provider, body, { index: knowledgeIndex, cache: assistantCache, signal, onFailure }));
      if (result === null) requireProvider();
      return result;
    }
    if (path === '/v1/assistant/document/summarize' && req.method === 'POST') {
      // An attached document's text with identifiers removed (again, here)
      // before the provider sees it (document_assistant.mjs).
      const body = await readJson(req, MAX_SUMMARY_BODY);
      requireProvider();
      return once(client, req, async () => {
        limit(`${client}:${address(req)}`, 'document-summary', SUMMARIES_PER_MINUTE);
        return run(() => summarizeRedacted(provider, body, { signal, onFailure: documentFailure }));
      });
    }
    if (path === '/v1/assistant/document/ask' && req.method === 'POST') {
      const body = await readJson(req);
      limit(`${client}:${address(req)}`, 'document-ask', ASSISTANT_PER_MINUTE);
      const result = await run(() => askRedacted(provider, body, { signal, onFailure: documentFailure }));
      if (result === null) requireProvider();
      return result;
    }
    if (path === '/v1/assistant/document/verify' && req.method === 'POST') {
      // Only a fingerprint and the printed reference: never the file or its text.
      const body = await readJson(req, 1024);
      onlyFields(body, ['sha256', 'reference', 'lang']);
      limit(`${client}:${address(req)}`, 'document-verify', ASSISTANT_PER_MINUTE);
      const lang = body.lang === 'ar' ? 'ar' : 'en';
      let result;
      try { result = verifyDocument(documentStore, body, { account: DEFAULT_ACCOUNT }); } catch { throw new GatewayError(400, 'invalid', 'Invalid document fingerprint.'); }
      if (!result.verified) return unverifiedReply(result.reason, lang, knowledgeIndex);
      return {
        status: 'verified', document_verified: true,
        handle: sessions.issue(result.doc.id, DEFAULT_ACCOUNT),
        document: documentCard(documentStore, result.doc, knowledgeIndex, { access: result.access, relationship: result.relationship ?? null }),
        evidence: evidenceLines(documentStore, result.doc),
      };
    }
    if (path === '/v1/assistant/document/explain' && req.method === 'POST') {
      const body = await readJson(req, 2048);
      onlyFields(body, ['handle', 'lang', 'simple']);
      const { doc, access, relationship } = openHandle(body.handle);
      // Without a language from the client, explain in the document's own language.
      const lang = ['en', 'ar'].includes(body.lang) ? body.lang : doc.language;
      const simple = body.simple === true;
      limit(`${client}:${address(req)}`, 'document-explain', ASSISTANT_PER_MINUTE);
      const key = `${doc.id}:${lang}:${simple}:${access}`;
      const cached = explanations.get(key);
      if (cached) return { ...cached, cached: true };
      const reply = await run(() => explainDocument(provider, documentStore, doc, { lang, index: knowledgeIndex, access, relationship, simple, signal, onFailure: documentFailure }));
      if (reply.source === 'deepseek') {
        if (explanations.size >= 300) explanations.delete(explanations.keys().next().value);
        explanations.set(key, reply);
      }
      return reply;
    }
    if (path === '/v1/assistant/document/followup' && req.method === 'POST') {
      const body = await readJson(req, MAX_ASSISTANT_BODY);
      onlyFields(body, ['handle', 'question', 'history', 'lang']);
      const { doc, access, relationship } = openHandle(body.handle);
      limit(`${client}:${address(req)}`, 'document-followup', ASSISTANT_PER_MINUTE);
      return run(() => answerDocumentFollowUp(provider, documentStore, doc, body, { index: knowledgeIndex, access, relationship, signal, onFailure: documentFailure }));
    }
    if (path === '/v1/assistant/document/explain-record' && req.method === 'POST') {
      // A document the app verified against its own database (verified_documents.mjs appRecordDocument).
      const body = await readJson(req, MAX_ASSISTANT_BODY);
      onlyFields(body, ['type', 'language', 'content', 'access', 'relationship', 'lang', 'simple']);
      let record;
      try { record = appRecordDocument(body); } catch (error) { throw new GatewayError(400, 'invalid', error.message); }
      limit(`${client}:${address(req)}`, 'document-explain', ASSISTANT_PER_MINUTE);
      const lang = ['en', 'ar'].includes(body.lang) ? body.lang : record.doc.language;
      return run(() => explainDocument(provider, documentStore, record.doc, { lang, index: knowledgeIndex, access: record.access, relationship: record.relationship, simple: body.simple === true, signal, onFailure: documentFailure }));
    }
    if (path === '/v1/assistant/document/followup-record' && req.method === 'POST') {
      const body = await readJson(req, MAX_ASSISTANT_BODY);
      onlyFields(body, ['type', 'language', 'content', 'access', 'relationship', 'question', 'history', 'lang']);
      let record;
      try { record = appRecordDocument(body); } catch (error) { throw new GatewayError(400, 'invalid', error.message); }
      limit(`${client}:${address(req)}`, 'document-followup', ASSISTANT_PER_MINUTE);
      return run(() => answerDocumentFollowUp(provider, documentStore, record.doc, { question: body.question, history: body.history, lang: body.lang }, { index: knowledgeIndex, access: record.access, relationship: record.relationship, signal, onFailure: documentFailure }));
    }
    if (path === '/v1/care-guide' && req.method === 'POST') {
      const body = await readJson(req, 512);
      onlyFields(body, ['topic', 'lang']);
      const topic = CARE_GUIDE_TOPICS.get(body.topic);
      if (!topic || !['en', 'ar'].includes(body.lang)) {
        throw new GatewayError(400, 'invalid', 'Choose a supported topic and language.');
      }
      limit(client);
      const key = `${CARE_GUIDE_REVISION}:patient:${body.lang}:${body.topic}`;
      const cached = careGuideCache.get(key);
      if (cached !== undefined) return { answer: cached, source: 'cache' };
      requireProvider();
      const answer = await run(async () => {
        const raw = await provider({
          messages: [
            { role: 'system', content: 'Explain only the supplied MyHealth facts or generic test definition. Do not give medical advice, interpret results, add URLs, or invent features. Return JSON with exactly one string field named answer.' },
            { role: 'user', content: `Reply in ${body.lang === 'ar' ? 'Arabic' : 'English'}. ${topic}` },
          ],
          maxTokens: 180,
          signal,
        });
        let value;
        try { value = JSON.parse(raw)?.answer; } catch { throw new InvalidReplyError('Expected JSON.'); }
        if (typeof value !== 'string' || !value.trim() || value.length > 750 ||
            /https?:\/\/|\b\d+(?:\.\d+)?\s*(?:mg|mcg|tablets?)\b/i.test(value) ||
            (CARE_GUIDE_VOCABULARY.has(body.topic) && RESULT_INTERPRETATION.test(value)) ||
            medicalContentIn(value, `${topic} ${CARE_GUIDE_VOCABULARY.get(body.topic) ?? ''}`).length) {
          throw new InvalidReplyError('Invalid guide answer.');
        }
        return value.trim();
      });
      careGuideCache.set(key, answer);
      return { answer, source: 'deepseek' };
    }
    if (path === '/v1/demo/sample-answer' && req.method === 'POST') {
      // Only a known sample, an allowlisted intent and a language: no visitor
      // text, history, PDF bytes or report text is accepted.
      const body = await readJson(req, 256);
      onlyFields(body, ['sampleId', 'intent', 'lang']);
      const sample = typeof body.sampleId === 'string' ? demoSamples.get(body.sampleId) : undefined;
      if (!sample) throw new GatewayError(400, 'unknown_sample', 'Choose a supported sample report.');
      if (typeof body.intent !== 'string' || !sample.intents.has(body.intent) || !['en', 'ar'].includes(body.lang)) {
        throw new GatewayError(400, 'invalid', 'Choose a supported question and language.');
      }
      limit(client, 'demo');
      const reply = { sampleId: sample.id, sha256: sample.sha256, intent: body.intent, lang: body.lang };
      const key = `${sample.sha256}:${body.lang}:${body.intent}`;
      const cached = demoCache.get(key);
      if (cached) return { ...reply, ...cached, source: 'cache' };
      requireProvider();
      const answer = await run(() => answerSample(provider, sample, body.intent, body.lang, { signal, timeoutMs: demoTimeoutMs }));
      demoCache.set(key, answer);
      return { ...reply, ...answer, source: 'deepseek' };
    }
    if (!allowLegacyText) throw new GatewayError(404, 'not_found', 'Endpoint unavailable.');
    if (path === '/v1/chat' && req.method === 'POST') {
      const body = await readJson(req);
      onlyFields(body, ['message', 'history']);
      limit(client);
      const result = await run(() => answerChat(provider, body, { signal }));
      if (result === null) requireProvider();
      return result;
    }
    if (path === '/v1/documents/summarize' && req.method === 'POST') {
      const body = await readJson(req, MAX_SUMMARY_BODY);
      onlyFields(body, ['text', 'lang', 'fileName', 'sourceChars', 'extractionComplete']);
      if (typeof body.text !== 'string' || !body.text.trim() || body.text.length > LIMITS.summaryTextChars) {
        throw new GatewayError(400, 'invalid', 'Invalid document text.');
      }
      if (body.lang !== undefined && !['en', 'ar'].includes(body.lang)) throw new GatewayError(400, 'invalid', 'Invalid language.');
      requireProvider();
      return once(client, req, async () => {
        limit(client, 'summary', SUMMARIES_PER_MINUTE);
        return run(() => summarizeDocument(provider, body, { signal }));
      });
    }
    if (path === '/v1/reports/chat' && req.method === 'POST') {
      const body = await readJson(req);
      onlyFields(body, ['text', 'question', 'history']);
      limit(client);
      const result = await run(() => answerQuestion(provider, body, { signal }));
      if (result === null) requireProvider();
      return result;
    }
    if (path === '/v1/reports/explain' && req.method === 'POST') {
      const body = await readJson(req, MAX_SUMMARY_BODY);
      onlyFields(body, ['text', 'lang']);
      if (typeof body.text !== 'string' || !body.text.trim() || body.text.length > 200000) {
        throw new GatewayError(400, 'invalid', 'Invalid report text.');
      }
      if (body.lang !== undefined && !['en', 'ar'].includes(body.lang)) throw new GatewayError(400, 'invalid', 'Invalid language.');
      limit(client, 'summary', SUMMARIES_PER_MINUTE);
      requireProvider();
      return run(() => explainReport(provider, { text: body.text, lang: body.lang ?? 'en' }, { signal }));
    }
    throw new GatewayError(404, 'not_found', 'Endpoint unavailable.');
  }

  const server = createServer(async (req, res) => {
    const headers = {
      'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff', 'Referrer-Policy': 'no-referrer',
      'Content-Security-Policy': "default-src 'none'; frame-ancestors 'none'",
    };
    // Stop provider work when the app cancels (closed connection).
    const controller = new AbortController();
    res.on('close', () => { if (!res.writableFinished) controller.abort(); });
    try {
      const origin = req.headers.origin;
      if (origin && !origins.includes(origin)) throw new GatewayError(403, 'origin_not_allowed', 'Origin not allowed.');
      if (origin) Object.assign(headers, { 'Access-Control-Allow-Origin': origin, Vary: 'Origin' });
      if (req.method === 'OPTIONS') {
        res.writeHead(204, { ...headers, 'Access-Control-Allow-Methods': 'GET,POST,OPTIONS',
          'Access-Control-Allow-Headers': 'Authorization,Content-Type,Idempotency-Key',
          'Access-Control-Max-Age': '600' });
        res.end(); return;
      }
      const result = await dispatch(req, new URL(req.url, 'http://localhost').pathname, controller.signal);
      res.writeHead(200, { ...headers, 'Content-Type': 'application/json' });
      res.end(JSON.stringify(result));
    } catch (error) {
      const known = error instanceof GatewayError;
      const status = known ? error.status : 500;
      res.writeHead(status, { ...headers, 'Content-Type': 'application/json' });
      res.end(JSON.stringify(known
        ? { error: error.message, code: error.code }
        : { error: 'Server could not complete the request.', code: 'server_error' }));
    }
  });
  server.requestTimeout = 180000; server.headersTimeout = 15000;
  return server;
}

/** Token hashes for REPORT_AI_CLIENT_TOKENS (comma-separated raw tokens). */
export function hashTokens(raw) {
  return (raw ?? '').split(',').map(t => t.trim()).filter(Boolean).map(t => sha256(t).toString('hex'));
}

// `node services/report_ai/server.mjs` — configuration from the environment
// (a secret store in production; never Git or a client build).
if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  let settings;
  try {
    settings = gatewayEnvironment(process.env);
  } catch (error) {
    console.error(error.message);
    process.exit(2);
  }
  const { key, tokens, origins, port, host, verifiedOnlyTokens, documentSessionKey } = settings;
  const model = process.env.DEEPSEEK_MODEL || DEFAULT_DEEPSEEK_MODEL;
  const server = createGateway({
    tokenHashes: hashTokens(tokens.join(',')),
    origins,
    provider: key ? deepseekProvider({ apiKey: key, model }) : undefined,
    // Behind a proxy (Render, Caddy) the caller's address is its first hop.
    trustProxy: process.env.REPORT_AI_TRUST_PROXY === 'true',
    verifiedOnlyHashes: hashTokens(verifiedOnlyTokens.join(',')),
    documentSessionKey,
  });
  server.listen(port, host, () => {
    // Never the key: only whether one is set, and the model name.
    console.log(`Report AI gateway on ${host}:${port}; DeepSeek ${key ? `configured (model ${model})` : 'NOT configured (503)'}; ${origins.length} allowed origin(s).`);
  });
}
