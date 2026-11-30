// MyHealth AI with an attached document: identifiers are removed before the
// provider sees anything, the summary and answers keep the medical rules,
// and JSON-mode slips are retried without JSON mode. The provider is a
// scripted fake (a mocked contract), not a live DeepSeek test.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createGateway, hashTokens } from './server.mjs';
import { askRedacted, redactDocument, summarizeRedacted } from './document_assistant.mjs';

const token = 'test-installation-token-not-a-provider-credential-123';

const DOCUMENT = [
  'MyHealth Clinic — Laboratory report',
  'Patient Name: Ali Hasan Synthetic',
  'CPR: 990112345',
  'Date of Birth: 12/03/1990',
  'Phone: +973 3912 3456',
  'Email: ali.synthetic@example.com',
  'Referring doctor: Dr Sara Synthetic',
  'HbA1c 7.9 % H (4.0-5.6)',
  'Fasting glucose 8.4 mmol/L',
  'Reference range: 4.0–5.6 mmol/L',
].join('\n');
const PRIVATE = ['Ali Hasan', '990112345', '12/03/1990', '3912', 'ali.synthetic@example.com', 'Sara Synthetic'];
const SICK_LEAVE = readFileSync(new URL('../../test/fixtures/documents/synthetic-sick-leave.txt', import.meta.url), 'utf8').replace(/\r\n/g, '\n');

const summaryReply = JSON.stringify({
  readable: true,
  overview: 'A laboratory report.',
  points: ['The document lists HbA1c 7.9 % with a High flag.', 'The document lists fasting glucose 8.4 mmol/L.'],
  quotes: ['HbA1c 7.9 % H (4.0-5.6)'],
});

test('identity lines and identifiers are removed; the clinical content stays', () => {
  const { text, redacted } = redactDocument(DOCUMENT);
  assert.equal(redacted, true);
  for (const secret of PRIVATE) assert.ok(!text.includes(secret), secret);
  assert.match(text, /Patient Name: \[removed\]/);
  assert.match(text, /HbA1c 7\.9 % H \(4\.0-5\.6\)/);
  assert.match(text, /Fasting glucose 8\.4 mmol\/L/);
  assert.match(text, /Reference range: 4\.0–5\.6 mmol\/L/);
  const ar = redactDocument('اسم المريض: علي حسن\nتاريخ الميلاد: 1990/03/12\nالهيموغلوبين 13.5');
  assert.doesNotMatch(ar.text, /علي حسن|1990/);
  assert.match(ar.text, /13\.5/);
});

test('the AI summary is made from redacted text only', async () => {
  const sent = [];
  const provider = async (payload) => { sent.push(payload); return summaryReply; };
  const r = await summarizeRedacted(provider, { text: DOCUMENT, lang: 'en' });
  assert.equal(r.source, 'deepseek');
  assert.equal(r.redacted, true);
  assert.equal(r.overview, 'A laboratory report.');
  assert.ok(r.points.some(p => p.includes('7.9')));
  const outbound = JSON.stringify(sent);
  for (const secret of PRIVATE) assert.ok(!outbound.includes(secret), secret);
});

test('sick-leave summary and lookup send certificate facts with private fields removed', async () => {
  const byRequest = [];
  const provider = async ({ messages }) => {
    byRequest.push(messages.filter(m => m.role === 'user').map(m => m.content).join('\n'));
    return byRequest.length === 1
      ? JSON.stringify({ readable: true, overview: 'A medical certificate.', points: ['Total 3 days.'], quotes: ['3 days'] })
      : JSON.stringify({ answer: 'The certificate lists 3 days.', supported: true, quotes: ['3 days'] });
  };
  await summarizeRedacted(provider, { text: SICK_LEAVE });
  await askRedacted(provider, { text: SICK_LEAVE, question: 'How many days does this certificate list?' });
  assert.equal(byRequest.length, 2);
  for (const outbound of byRequest) {
    assert.doesNotMatch(outbound, /Casey Example|sample_804|13 September 1985|Age 41|AB-|Morgan Example|EX-40286|K7P2M-X6W4N|certificate-reference-example|Seasonal rhinitis|migraine|Loratadine|Magnesium|once daily with food|No known allergies recorded/i);
    assert.match(outbound, /Reason unwell\nFrom 12 Nov 2026\nTo \(inclusive\) 14 Nov 2026\nTotal\n3 days/);
  }
});

test('an empty or wrapped JSON-mode reply is retried without JSON mode', async () => {
  const modes = [];
  const provider = async ({ json }) => {
    modes.push(json);
    if (json !== false) return '   ';
    return `Here is the summary:\n${summaryReply}`;
  };
  // An empty reply in JSON mode surfaces as a provider error in production;
  // the fake returns blank text, which the parser rejects the same way.
  const r = await summarizeRedacted(provider, { text: DOCUMENT, lang: 'en' });
  // First call: JSON mode (the default, json unset); retry: json false.
  assert.deepEqual(modes.map(json => json !== false), [true, false]);
  assert.equal(r.overview, 'A laboratory report.');
});

test('questions: facts from the redacted document; medical questions refused without the provider', async () => {
  const sent = [];
  const provider = async (payload) => {
    sent.push(payload);
    return JSON.stringify({ answer: 'The document lists fasting glucose 8.4 mmol/L.', supported: true, quotes: ['Fasting glucose 8.4 mmol/L'], action: null, medical: false });
  };
  const r = await askRedacted(provider, { text: DOCUMENT, question: 'What value does the document list for glucose? My CPR is 990112345' });
  assert.equal(r.source, 'deepseek');
  assert.equal(r.supported, true);
  assert.deepEqual(r.quotes, ['Fasting glucose 8.4 mmol/L']);
  for (const secret of PRIVATE) assert.ok(!JSON.stringify(sent).includes(secret), secret);

  const medical = await askRedacted(provider, { text: DOCUMENT, question: 'Is my glucose dangerous? Should I take insulin?' });
  assert.equal(medical.refusal, true);
  assert.equal(medical.source, 'local');
  assert.match(medical.note, /999/);
  assert.equal(sent.length, 1, 'the medical question never reached the provider');
});

test('gateway: endpoints, strict fields, provider required', async (t) => {
  const server = createGateway({ tokenHashes: hashTokens(token), provider: async () => summaryReply, log: { warn() {} } });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise(resolve => server.close(resolve)));
  const base = `http://127.0.0.1:${server.address().port}`;
  const post = (path, body) => fetch(`${base}${path}`, {
    method: 'POST', headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' }, body: JSON.stringify(body),
  });
  const health = await (await fetch(`${base}/v1/health`, { headers: { Authorization: `Bearer ${token}` } })).json();
  assert.equal(health.assistantDocuments, true);
  const ok = await post('/v1/assistant/document/summarize', { text: DOCUMENT, lang: 'en' });
  assert.equal(ok.status, 200);
  assert.equal((await ok.json()).source, 'deepseek');
  assert.equal((await post('/v1/assistant/document/summarize', { text: DOCUMENT, patientName: 'x' })).status, 400);
  assert.equal((await post('/v1/assistant/document/ask', { text: DOCUMENT })).status, 400);

  const offline = createGateway({ tokenHashes: hashTokens(token) });
  await new Promise(resolve => offline.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise(resolve => offline.close(resolve)));
  const off = await fetch(`http://127.0.0.1:${offline.address().port}/v1/assistant/document/summarize`, {
    method: 'POST', headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ text: DOCUMENT }),
  });
  assert.equal(off.status, 503);
});
