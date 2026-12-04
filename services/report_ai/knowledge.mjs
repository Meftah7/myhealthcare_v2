// The MyHealth AI knowledge base (assets/ai/myhealth_ai_knowledge.json):
// loading, validation and retrieval.
//
// The file is the single source of application knowledge for the in-app
// assistant: pages, buttons, services, features and the navigation targets
// each role may be offered. It is bundled into the app (which resolves a
// target id to a route itself) and read here (which tells the model what
// exists and which target ids it may suggest). It holds no secrets and no
// patient data; validation rejects a file that looks like it does.

import { existsSync, readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

export const ROLES = Object.freeze(['guest', 'patient', 'staff', 'admin']);
export const STAFF_ROLES = Object.freeze(['doctor', 'dentist', 'nurse', 'receptionist', 'pharmacist']);
const TOP_LEVEL = [
  'application', 'assistant', 'user_roles', 'navigation_routes', 'pages', 'buttons', 'services',
  'features', 'medical_reports', 'conversation', 'security', 'privacy', 'response_format',
];
const SECRET = /\bsk-[A-Za-z0-9]{16,}|\b(api[_ -]?key|secret|password|token)\s*[:=]\s*\S{6,}|BEGIN (RSA |EC )?PRIVATE KEY/i;
const ID = /^[a-z][a-z0-9_]{1,63}$/;

/** Where the file lives in the repository and in the gateway image. */
const CANDIDATES = [
  new URL('../../assets/ai/myhealth_ai_knowledge.json', import.meta.url),
  new URL('../assets/ai/myhealth_ai_knowledge.json', import.meta.url),
];

export function knowledgePath() {
  for (const url of CANDIDATES) {
    const path = fileURLToPath(url);
    if (existsSync(path)) return path;
  }
  throw new Error('myhealth_ai_knowledge.json not found.');
}

const bilingual = v => v && typeof v === 'object' && typeof v.en === 'string' && v.en.trim() &&
  typeof v.ar === 'string' && v.ar.trim();

/**
 * Throws with every problem found: missing or empty sections, duplicate or
 * malformed ids, targets without a route, unknown roles, dangling
 * references, or anything that looks like a credential.
 */
export function validateKnowledge(k) {
  const problems = [];
  const fail = m => problems.push(m);
  if (!k || typeof k !== 'object') throw new Error('Knowledge must be an object.');
  for (const key of TOP_LEVEL) {
    const v = k[key];
    if (v === undefined || v === null) fail(`missing section ${key}`);
    else if (Array.isArray(v) ? v.length === 0 : typeof v === 'object' && Object.keys(v).length === 0) fail(`empty section ${key}`);
  }
  if (typeof k.revision !== 'string' || !k.revision) fail('missing revision');
  if (SECRET.test(JSON.stringify(k))) fail('the file looks like it contains a credential');

  const roles = new Set((k.user_roles ?? []).map(r => r.id));
  for (const r of ROLES) if (!roles.has(r)) fail(`user_roles lacks ${r}`);
  const checkRoles = (where, list, staff) => {
    if (!Array.isArray(list) || list.length === 0) fail(`${where}: no roles`);
    for (const r of list ?? []) if (!ROLES.includes(r)) fail(`${where}: unknown role ${r}`);
    for (const s of staff ?? []) if (!STAFF_ROLES.includes(s)) fail(`${where}: unknown staff role ${s}`);
  };

  const targets = new Map();
  for (const t of k.navigation_routes ?? []) {
    if (!ID.test(t.id ?? '')) fail(`target id ${t.id}`);
    if (targets.has(t.id)) fail(`duplicate target ${t.id}`);
    targets.set(t.id, t);
    if (typeof t.route !== 'string' || !t.route.startsWith('/') || t.route.includes(':') || t.route.includes('//')) {
      fail(`target ${t.id}: route must be a fixed in-app path`);
    }
    if (!bilingual(t.label)) fail(`target ${t.id}: label needs en and ar`);
    checkRoles(`target ${t.id}`, t.roles, t.staff_roles);
  }

  const pages = new Set();
  for (const p of k.pages ?? []) {
    if (!ID.test(p.id ?? '') || pages.has(p.id)) fail(`page id ${p.id}`);
    pages.add(p.id);
    if (!bilingual(p.name)) fail(`page ${p.id}: name needs en and ar`);
    if (typeof p.route !== 'string' || !p.route.startsWith('/')) fail(`page ${p.id}: route`);
    if (p.navigation_target !== null && !targets.has(p.navigation_target)) fail(`page ${p.id}: unknown target ${p.navigation_target}`);
    if (p.navigation_target === null && !p.route.includes(':')) fail(`page ${p.id}: a fixed route needs a target`);
    for (const f of ['description', 'purpose', 'availability']) if (typeof p[f] !== 'string' || !p[f].trim()) fail(`page ${p.id}: ${f}`);
    for (const f of ['available_actions', 'required_permissions', 'required_parameters', 'related_pages', 'keywords']) {
      if (!Array.isArray(p[f])) fail(`page ${p.id}: ${f}`);
    }
    if (!p.keywords?.length) fail(`page ${p.id}: keywords`);
    if (!Array.isArray(p.common_questions?.en) || !Array.isArray(p.common_questions?.ar)) fail(`page ${p.id}: common_questions`);
    checkRoles(`page ${p.id}`, p.roles, p.staff_roles);
  }
  for (const p of k.pages ?? []) for (const r of p.related_pages ?? []) if (!pages.has(r)) fail(`page ${p.id}: unknown related ${r}`);

  for (const b of k.buttons ?? []) {
    if (!ID.test(b.id ?? '')) fail(`button id ${b.id}`);
    if (!bilingual(b.name)) fail(`button ${b.id}: name`);
    if (b.page !== 'assistant' && !pages.has(b.page)) fail(`button ${b.id}: unknown page ${b.page}`);
    checkRoles(`button ${b.id}`, b.roles, b.staff_roles);
  }
  for (const s of k.services ?? []) {
    if (!ID.test(s.id ?? '')) fail(`service id ${s.id}`);
    if (!bilingual(s.name)) fail(`service ${s.id}: name`);
    if (!targets.has(s.navigation_target)) fail(`service ${s.id}: unknown target`);
    for (const a of s.available_actions ?? []) if (!targets.has(a)) fail(`service ${s.id}: unknown action ${a}`);
    if (!Array.isArray(s.steps?.en) || !s.steps.en.length || !Array.isArray(s.steps?.ar) || !s.steps.ar.length) fail(`service ${s.id}: steps`);
    checkRoles(`service ${s.id}`, s.allowed_roles);
  }
  for (const f of k.features ?? []) {
    if (!ID.test(f.id ?? '')) fail(`feature id ${f.id}`);
    checkRoles(`feature ${f.id}`, f.roles);
  }
  // The verified-document registry (verified_documents.mjs): optional for the
  // app, required to be consistent when present.
  const da = k.document_analysis;
  if (da !== undefined) {
    if (da.accepted_issuer !== 'MyHealth' || da.allow_external_documents !== false || da.allow_modified_documents !== false ||
        da.require_authenticity_verification !== true || da.require_access_permission !== true || da.require_integrity_verification !== true ||
        da.allow_medical_advice !== false || da.allow_diagnosis !== false || da.allow_recovery_guarantees !== false) {
      fail('document_analysis: the safety switches must stay off/on as documented');
    }
    if (da.privacy?.send_raw_documents_to_ai_provider !== false || da.privacy?.send_patient_identity_to_ai_provider !== false) fail('document_analysis: privacy');
    if (!bilingual(da.verification?.unverified_reply)) fail('document_analysis: unverified_reply');
    const services = new Set((k.services ?? []).map(s => s.id));
    const seen = new Set();
    for (const t of da.supported_document_types ?? []) {
      const where = `document type ${t.id}`;
      if (!ID.test(t.id ?? '') || seen.has(t.id) || seen.has(t.app_type)) fail(`${where}: id`);
      seen.add(t.id); seen.add(t.app_type);
      if (!bilingual(t.name) || !bilingual(t.purpose)) fail(`${where}: name and purpose need en and ar`);
      for (const f of ['expected_structure', 'important_fields', 'fields_not_shared_with_ai', 'sections', 'follow_up_actions', 'related_services', 'navigation_targets']) {
        if (!Array.isArray(t[f]) || !t[f].length) fail(`${where}: ${f}`);
      }
      for (const s of t.sections ?? []) if (!(da.response_sections ?? []).includes(s)) fail(`${where}: unknown section ${s}`);
      for (const id of [...(t.follow_up_actions ?? []), ...(t.navigation_targets ?? [])]) {
        const target = targets.get(id);
        if (!target || !target.roles.includes('patient')) fail(`${where}: target ${id} is not a patient page`);
      }
      for (const s of t.related_services ?? []) if (!services.has(s)) fail(`${where}: unknown service ${s}`);
      if (typeof t.health_related !== 'boolean' || typeof t.health_status?.applicable !== 'boolean') fail(`${where}: health flags`);
      if (!t.verification?.match_exact_file_sha256 || t.verification?.content_source !== 'trusted_registry') fail(`${where}: verification`);
      for (const r of ['patient', 'staff', 'admin']) if (!t.roles?.[r]?.access) fail(`${where}: roles.${r}`);
    }
    if (!seen.size) fail('document_analysis: no supported_document_types');
  }
  if (problems.length) throw new Error('Invalid knowledge: ' + problems.join('; '));
  return k;
}

export function loadKnowledge(path = knowledgePath()) {
  return validateKnowledge(JSON.parse(readFileSync(path, 'utf8')));
}

// --- Matching ----------------------------------------------------------------

/** Lower case, Arabic letters unified, punctuation removed. */
export function normalize(text) {
  return String(text).toLowerCase()
    .replace(/[ً-ْٰـ]/g, '')
    .replace(/[أإآ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى/g, 'ي')
    .replace(/[^\p{L}\p{N}\s]/gu, ' ')
    .replace(/\s+/g, ' ').trim();
}

const STOP = new Set(['the', 'and', 'for', 'how', 'can', 'what', 'where', 'with', 'this', 'that', 'my', 'do', 'does', 'you', 'your', 'are', 'is', 'to', 'in', 'of', 'a', 'an', 'it', 'me', 'i', 'من', 'في', 'على', 'الى', 'عن', 'كيف', 'اين', 'ما', 'هل', 'ان']);
const tokens = text => normalize(text).split(' ').filter(t => t.length > 2 && !STOP.has(t));

const visible = (entry, role, staffRole) => {
  const roles = entry.roles ?? entry.allowed_roles ?? [];
  if (!roles.includes(role)) return false;
  return !entry.staff_roles || (staffRole != null && entry.staff_roles.includes(staffRole));
};

/** Builds the lookups the assistant uses for one knowledge file. */
export function createKnowledgeIndex(knowledge) {
  const k = validateKnowledge(knowledge);
  const targets = new Map(k.navigation_routes.map(t => [t.id, t]));
  const entries = [
    ...k.pages.map(e => ({ kind: 'page', e })),
    ...k.services.map(e => ({ kind: 'service', e })),
    ...k.buttons.map(e => ({ kind: 'button', e })),
    ...k.features.map(e => ({ kind: 'feature', e })),
  ].map(({ kind, e }) => ({
    kind, e,
    phrases: [e.name.en, e.name.ar, ...(e.keywords ?? [])].map(normalize).filter(Boolean),
    words: new Set(tokens([e.description, ...(e.common_questions?.en ?? []), ...(e.common_questions?.ar ?? [])].join(' '))),
  }));

  /** May [role] (and [staffRole]) be offered target [id]? */
  function allowed(id, role, staffRole) {
    const t = targets.get(id);
    return Boolean(t) && visible(t, role, staffRole);
  }

  function score(item, text) {
    const n = ` ${normalize(text)} `;
    let s = 0;
    for (const p of item.phrases) {
      if (p.length > 1 && n.includes(` ${p} `)) s += 3 + Math.min(p.split(' ').length, 3);
    }
    for (const w of tokens(text)) if (item.words.has(w)) s += 0.5;
    return s;
  }

  /** The knowledge entries most relevant to [text] that [role] may see. */
  function retrieve(text, role, staffRole, limit = 6) {
    return entries
      .filter(item => visible(item.e, role, staffRole))
      .map(item => ({ item, s: score(item, text) }))
      .filter(x => x.s > 0)
      .sort((a, b) => b.s - a.s)
      .slice(0, limit)
      .map(({ item, s }) => ({ kind: item.kind, entry: item.e, score: s }));
  }

  /**
   * The one page a plain "open X" request clearly means, or null when the
   * best match is not clearly ahead of the next one.
   */
  function clearTarget(text, role, staffRole) {
    const found = retrieve(text, role, staffRole, 4)
      .map(r => ({ ...r, target: r.entry.navigation_target }))
      .filter(r => r.target && allowed(r.target, role, staffRole));
    if (!found.length || found[0].score < 4) return null;
    const next = found.find(r => r.target !== found[0].target);
    return !next || found[0].score >= next.score * 1.5 ? targets.get(found[0].target) : null;
  }

  /** Every entry for another role that [text] names — for access_denied. */
  function restrictedMatch(text, role, staffRole) {
    const n = ` ${normalize(text)} `;
    return entries.some(item => !visible(item.e, role, staffRole) && item.kind === 'page' &&
      item.phrases.some(p => p.split(' ').length >= 2 && n.includes(` ${p} `)));
  }

  return {
    revision: k.revision,
    knowledge: k,
    target: id => targets.get(id) ?? null,
    allowed,
    targetsFor: (role, staffRole) => k.navigation_routes.filter(t => visible(t, role, staffRole)),
    retrieve,
    clearTarget,
    restrictedMatch,
    label: (id, lang) => targets.get(id)?.label?.[lang === 'ar' ? 'ar' : 'en'] ?? null,
    roleInfo: id => k.user_roles.find(r => r.id === id) ?? null,
  };
}
