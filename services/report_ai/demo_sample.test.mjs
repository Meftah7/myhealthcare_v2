import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createGateway, hashTokens } from './server.mjs';
import { loadDemoSamples, prepareSample, validateSampleReply } from './demo_sample.mjs';

const token = 'test-installation-token-not-a-provider-credential-123';
const origin = 'https://myhealthbh.online';
const SAMPLE = 'myhealth-sample-lab-report';
const fixture = JSON.parse(readFileSync(new URL('./demo_samples/myhealth-sample-lab-report.json', import.meta.url), 'utf8'));
const [, sample] = prepareSample(fixture);
const hb = fixture.report.results.find(r => r.key === 'hemoglobin');

/** A stand-in provider that answers only from the DOCUMENT block it was sent. */
function documentReader(outbound) {
  return async ({ messages }) => {
    outbound.push(messages);
    const doc = messages[1].content.split('<<<DOCUMENT\n')[1].split('\nDOCUMENT>>>')[0];
    const line = doc.split('\n').find(l => /^Hemoglobin /.test(l));
    const date = doc.match(/Report date: (.+)/)[1];
    const plt = doc.split('\n').find(l => /^Platelet count /.test(l));
    if (messages[1].content.includes('Summarize')) {
      return JSON.stringify({
        answer: `This fictional lab report is dated ${date}. It lists ${line}. It lists ${plt}. The note says no reference ranges are listed.`,
        facts: [{ field: 'report_date', page: 1 }, { field: 'result:hemoglobin', page: 1 }, { field: 'result:platelet_count', page: 1 }, { field: 'note:0', page: 1 }],
      });
    }
    return JSON.stringify({ answer: `The report lists ${line}.`, facts: [{ field: 'result:hemoglobin', page: 1 }] });
  };
}

async function start(t, options) {
  const server = createGateway({ tokenHashes: hashTokens(token), origins: [origin], ...options });
  // fetch refuses some ports (e.g. 6000, 10080); pick another if one is assigned.
  for (;;) {
    await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
    const probe = await fetch(`http://127.0.0.1:${server.address().port}/`).catch(error => error);
    if (!(probe instanceof Error && /bad port/.test(String(probe.cause?.message)))) break;
    await new Promise(resolve => server.close(resolve));
  }
  t.after(() => new Promise(resolve => server.close(resolve)));
  const base = `http://127.0.0.1:${server.address().port}`;
  const post = (body, headers = {}) => fetch(`${base}/v1/demo/sample-answer`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json', Origin: origin, ...headers },
    body: typeof body === 'string' ? body : JSON.stringify(body),
  });
  return { base, post };
}

test('the bundled fixture loads with its page references and allowlisted intents', () => {
  const samples = loadDemoSamples();
  assert.deepEqual([...samples.keys()], [SAMPLE]);
  const loaded = samples.get(SAMPLE);
  assert.equal(loaded.facts.get('result:hemoglobin').page, 1);
  assert.ok(loaded.intents.has('summary') && loaded.intents.has('result:hemoglobin') && loaded.intents.has('result:platelet_count'));
  assert.ok(!loaded.intents.has('chat'));
});

test('a sample answer is grounded in the fixture, validated, cited by page, then cached', async (t) => {
  const outbound = [];
  const { base, post } = await start(t, { provider: documentReader(outbound) });
  const health = await (await fetch(`${base}/v1/health`, { headers: { Authorization: `Bearer ${token}` } })).json();
  assert.equal(health.demoSample, true);

  const first = await post({ sampleId: SAMPLE, intent: 'result:hemoglobin', lang: 'en' });
  assert.equal(first.status, 200);
  assert.equal(first.headers.get('access-control-allow-origin'), origin);
  const body = await first.json();
  assert.equal(body.source, 'deepseek');
  assert.equal(body.sha256, fixture.sha256);
  assert.ok(body.answer.includes(`${hb.value} ${hb.unit}`));
  assert.deepEqual(body.citations.map(c => [c.field, c.page]), [['result:hemoglobin', 1]]);
  // The provider saw the fixture text, never visitor input.
  assert.equal(outbound.length, 1);
  assert.ok(outbound[0][1].content.includes(`Hemoglobin ${hb.text}`));

  const again = await (await post({ sampleId: SAMPLE, intent: 'result:hemoglobin', lang: 'en' })).json();
  assert.equal(again.source, 'cache');
  assert.equal(outbound.length, 1);

  const summary = await (await post({ sampleId: SAMPLE, intent: 'summary', lang: 'en' })).json();
  assert.equal(summary.source, 'deepseek');
  assert.deepEqual(summary.citations.map(c => c.field).sort(), ['note:0', 'report_date', 'result:hemoglobin', 'result:platelet_count']);
});

test('only a known sample, an allowlisted intent and a language are accepted', async (t) => {
  let calls = 0;
  const { base, post } = await start(t, { provider: async () => { calls++; return '{}'; } });
  const cases = [
    [{ sampleId: 'other-report', intent: 'summary', lang: 'en' }, 400, 'unknown_sample'],
    [{ sampleId: '../myhealth-sample-lab-report', intent: 'summary', lang: 'en' }, 400, 'unknown_sample'],
    [{ intent: 'summary', lang: 'en' }, 400, 'unknown_sample'],
    [{ sampleId: SAMPLE, intent: 'diagnose', lang: 'en' }, 400, 'invalid'],
    [{ sampleId: SAMPLE, intent: 'result:cholesterol', lang: 'en' }, 400, 'invalid'],
    [{ sampleId: SAMPLE, intent: 'summary', lang: 'fr' }, 400, 'invalid'],
    [{ sampleId: SAMPLE, intent: ['summary'], lang: 'en' }, 400, 'invalid'],
    [{ sampleId: SAMPLE, intent: 'summary', lang: 'en', message: 'Is my hemoglobin normal?' }, 400, 'invalid'],
    [{ sampleId: SAMPLE, intent: 'summary', lang: 'en', text: 'Hemoglobin 9.1 g/dL' }, 400, 'invalid'],
    [{ sampleId: SAMPLE, intent: 'summary', lang: 'en', history: [] }, 400, 'invalid'],
    ['not json', 400, 'invalid'],
    [JSON.stringify({ sampleId: SAMPLE, intent: 'summary', lang: 'en', pad: 'x'.repeat(400) }), 413, 'too_large'],
  ];
  for (const [body, status, code] of cases) {
    const response = await post(body);
    assert.equal(response.status, status, JSON.stringify(body).slice(0, 80));
    assert.equal((await response.json()).code, code);
  }
  assert.equal((await post({ sampleId: SAMPLE, intent: 'summary', lang: 'en' }, { Authorization: 'Bearer wrong-token-wrong-token-wrong-token-00' })).status, 401);
  assert.equal((await post({ sampleId: SAMPLE, intent: 'summary', lang: 'en' }, { Origin: 'https://evil.example' })).status, 403);
  assert.equal((await post('{"sampleId":"x"}', { 'Content-Type': 'text/plain' })).status, 415);
  assert.equal(calls, 0);
  // Legacy free-text routes stay disabled.
  for (const path of ['/v1/chat', '/v1/documents/summarize', '/v1/reports/chat', '/v1/reports/explain']) {
    const legacy = await fetch(base + path, { method: 'POST', headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' }, body: '{"message":"hi"}' });
    assert.equal(legacy.status, 404);
  }
});

test('provider timeout, failure and missing configuration map to codes', async (t) => {
  const slow = await start(t, {
    demoTimeoutMs: 50,
    provider: ({ signal }) => new Promise((_, reject) => signal.addEventListener('abort', () => {
      const error = new Error('aborted'); error.name = 'AbortError'; reject(Object.assign(error, { kind: 'timeout' }));
    })),
  });
  // A ProviderError-free rejection maps to provider_failed; the real DeepSeek
  // provider reports aborts as ProviderError('timeout') → provider_timeout.
  const timedOut = await slow.post({ sampleId: SAMPLE, intent: 'summary', lang: 'en' });
  assert.ok([502, 504].includes(timedOut.status));

  const { deepseekProvider } = await import('./assistant.mjs');
  const hanging = await start(t, {
    demoTimeoutMs: 50,
    provider: deepseekProvider({ apiKey: 'test-key-not-real-0000', fetchImpl: (_url, { signal }) => new Promise((_, reject) => signal.addEventListener('abort', () => reject(new Error('aborted')))) }),
  });
  const real = await hanging.post({ sampleId: SAMPLE, intent: 'summary', lang: 'en' });
  assert.equal(real.status, 504);
  assert.equal((await real.json()).code, 'provider_timeout');

  const none = await start(t, { provider: undefined });
  const unconfigured = await none.post({ sampleId: SAMPLE, intent: 'summary', lang: 'en' });
  assert.equal(unconfigured.status, 503);
  assert.equal((await unconfigured.json()).code, 'not_configured');

  const invalid = await start(t, { provider: async () => JSON.stringify({ answer: 'Your hemoglobin is normal.', facts: [] }) });
  const rejected = await invalid.post({ sampleId: SAMPLE, intent: 'result:hemoglobin', lang: 'en' });
  assert.equal(rejected.status, 502);
  assert.equal((await rejected.json()).code, 'invalid_reply');
});

test('replies that change, judge or invent facts are rejected', () => {
  const ok = (answer, facts = [{ field: 'result:hemoglobin', page: 1 }]) => JSON.stringify({ answer, facts });
  const printed = `${hb.value} ${hb.unit}`;
  assert.equal(validateSampleReply(ok(`The report lists Hemoglobin as ${printed}.`), sample, 'result:hemoglobin').citations[0].page, 1);
  for (const [raw, why] of [
    [ok('The report lists Hemoglobin as 12.9 g/dL.'), 'changed value'],
    [ok(`Hemoglobin is ${printed}, which is normal.`), 'judgement'],
    [ok(`Hemoglobin is ${printed}. This may indicate anemia.`), 'interpretation'],
    [ok(`Hemoglobin is ${printed}. You should see a doctor.`), 'advice'],
    [ok(`Hemoglobin is ${printed}. See https://example.com`), 'link'],
    [ok(`Hemoglobin is ${printed}.`, [{ field: 'result:hemoglobin', page: 2 }]), 'wrong page'],
    [ok(`Hemoglobin is ${printed}.`, [{ field: 'result:cholesterol', page: 1 }]), 'unknown fact'],
    [ok('The report lists a hemoglobin result.'), 'value omitted'],
    [ok(`الهيموغلوبين ${printed} وهو طبيعي.`), 'Arabic judgement'],
    ['not json', 'not JSON'],
  ]) assert.throws(() => validateSampleReply(raw, sample, 'result:hemoglobin'), undefined, why);
});

test('answers follow the fixture: a changed PDF value changes what is accepted and sent', async (t) => {
  const changed = structuredClone(fixture);
  changed.sha256 = 'f'.repeat(64);
  changed.report.results[0].value = '11.2';
  changed.report.results[0].text = '11.2 g/dL';
  changed.pages[0].lines = changed.pages[0].lines.map(l => l.replace(`Hemoglobin ${hb.text}`, 'Hemoglobin 11.2 g/dL'));
  const [, modified] = prepareSample(changed);
  assert.throws(() => validateSampleReply(JSON.stringify({ answer: `The report lists Hemoglobin as ${hb.text}.`, facts: [] }), modified, 'result:hemoglobin'));
  const outbound = [];
  const { post } = await start(t, { demoSamples: new Map([[SAMPLE, modified]]), provider: documentReader(outbound) });
  const body = await (await post({ sampleId: SAMPLE, intent: 'result:hemoglobin', lang: 'en' })).json();
  assert.match(body.answer, /11\.2 g\/dL/);
  assert.equal(body.sha256, 'f'.repeat(64));
  assert.ok(!outbound[0][1].content.includes(hb.text));
});
