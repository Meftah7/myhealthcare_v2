import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createGateway, hashTokens } from './server.mjs';

const token = 'test-installation-token-not-a-provider-credential-123';

test('Care Navigator sends fixed topics, rejects extra input, and caches by language and topic', async (t) => {
  const outbound = [];
  const server = createGateway({
    tokenHashes: hashTokens(token),
    provider: async (payload) => {
      outbound.push(payload);
      const prompt = payload.messages[1].content;
      const answer = prompt.includes('appointment history')
        ? 'Open appointment history and select the visit to see if Reschedule is available.'
        : prompt.includes('creatinine')
          ? 'Take 10 mg of this medication.'
          : 'Hemoglobin carries oxygen in red blood cells.';
      return JSON.stringify({ answer });
    },
  });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise(resolve => server.close(resolve)));
  const url = `http://127.0.0.1:${server.address().port}/v1/care-guide`;
  const post = (body) => fetch(url, {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  for (const body of [
    { topic: 'hemoglobin', lang: 'en', text: 'Synthetic CPR 123456789' },
    { topic: 'Synthetic Patient 10.4', lang: 'en' },
    { topic: 'hemoglobin', lang: ['ar'] },
  ]) assert.equal((await post(body)).status, 400);
  for (const path of ['/v1/chat', '/v1/documents/summarize', '/v1/reports/chat', '/v1/reports/explain']) {
    const legacy = await fetch(new URL(path, url), {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ text: 'Synthetic patient report', message: 'Synthetic private message' }),
    });
    assert.equal(legacy.status, 404);
  }
  assert.equal(outbound.length, 0);

  const first = await (await post({ topic: 'hemoglobin', lang: 'en' })).json();
  const second = await (await post({ topic: 'hemoglobin', lang: 'en' })).json();
  assert.equal(first.source, 'deepseek');
  assert.equal(second.source, 'cache');
  assert.equal(second.answer, first.answer);
  assert.equal(outbound.length, 1);
  assert.match(outbound[0].messages[1].content, /hemoglobin test measures/);
  assert.doesNotMatch(JSON.stringify(outbound), /123456789|Synthetic Patient|10\.4/);

  assert.equal((await (await post({ topic: 'hemoglobin', lang: 'ar' })).json()).source, 'deepseek');
  assert.match(outbound[1].messages[1].content, /Arabic/);
  assert.equal((await (await post({ topic: 'manageAppointment', lang: 'en' })).json()).source, 'deepseek');
  assert.match(outbound[2].messages[1].content, /appointment history/);
  assert.equal((await post({ topic: 'creatinine', lang: 'en' })).status, 502);
});

test('Lab topics accept generic definitions in English and Arabic but not interpretations or advice', async (t) => {
  let reply = '';
  const server = createGateway({ tokenHashes: hashTokens(token), provider: async () => JSON.stringify({ answer: reply }) });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise(resolve => server.close(resolve)));
  const url = `http://127.0.0.1:${server.address().port}/v1/care-guide`;
  const ask = async (topic, lang, answer) => {
    reply = answer;
    return (await fetch(url, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ topic, lang }),
    })).status;
  };
  // Rejected replies are not cached, so each topic can be asked again.
  assert.equal(await ask('hba1c', 'en', 'HbA1c helps diagnose diabetes.'), 502);
  assert.equal(await ask('creatinine', 'en', 'High creatinine can mean your kidneys are failing.'), 502);
  assert.equal(await ask('glucose', 'ar', 'ارتفاع السكر في الدم يحتاج إلى علاج.'), 502);
  assert.equal(await ask('glucose', 'en', 'Low glucose means you need insulin.'), 502);
  for (const [topic, lang, answer] of [
    ['hba1c', 'en', 'An HbA1c test measures the share of hemoglobin in red blood cells with glucose attached, reflecting average blood sugar over about three months.'],
    ['creatinine', 'en', 'A creatinine test measures creatinine, a waste product from muscles, in your blood to show how well your kidneys filter it.'],
    ['hba1c', 'ar', 'يقيس اختبار الهيموغلوبين السكري متوسط مستوى السكر في الدم خلال الأشهر الثلاثة الماضية.'],
    ['hemoglobin', 'ar', 'يقيس اختبار الهيموغلوبين كمية البروتين الذي ينقل الأكسجين في خلايا الدم الحمراء.'],
    ['glucose', 'ar', 'يقيس اختبار الجلوكوز كمية السكر في الدم.'],
    ['hemoglobin', 'ar', 'يقيس فحص الهيموجلوبين كمية البروتين الذي ينقل الأكسجين في كريات الدم الحمراء.'],
    ['hba1c', 'ar', 'يقيس اختبار السكر التراكمي متوسط السكر في الدم خلال ثلاثة أشهر.'],
    ['creatinine', 'ar', 'يقيس اختبار الكرياتينين مستوى الكرياتينين في الدم، وهو من فضلات العضلات تصفيه الكلى.'],
  ]) assert.equal(await ask(topic, lang, answer), 200, `${topic}/${lang}`);
});
