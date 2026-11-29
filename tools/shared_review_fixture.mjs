// Synthetic browser acceptance for the shared admin review queues only;
// never imports or approves real clinic data. Serves the shared API on
// 127.0.0.1:8787 with the English PDF renderer and the TEST-ONLY simulated
// payment provider, then seeds (through the normal API) two issued
// sick-leave certificates and three online payment submissions:
//   SIM-OK-25000-WEB  settles     SIM-WAIT-WEB  provider has no outcome
//   SIM-DOWN-WEB      provider unreachable
// Use with: node tools/serve_local.mjs build/web 8080 http://127.0.0.1:8787
import { mkdirSync, writeFileSync } from 'node:fs';
import { randomBytes } from 'node:crypto';
import { resolve } from 'node:path';
import { Store, id } from '../services/shared_api/store.mjs';
import { createApi } from '../services/shared_api/server.mjs';
import { simulatedPaymentProvider } from '../services/shared_api/review_ops.mjs';
import { renderEnglishPdf, startWorkers } from '../services/shared_api/workers.mjs';

const directory = resolve('.tmp', `review-acceptance-${Date.now()}`);
mkdirSync(directory, { recursive: true });
const store = new Store({ directory: resolve(directory, 'data'), fileKey: randomBytes(32).toString('hex') });
const password = 'Synthetic-Test-Password-2026!';
const patient = store.addUser({ email: 'patient@test.demo', name: 'Synthetic Review Patient', role: 'patient', password });
const doctor = store.addUser({ email: 'doctor@test.demo', name: 'Synthetic Issuing Doctor', role: 'staff', job: 'doctor', password, credentialUntil: Date.now() + 86400000 });
store.addUser({ email: 'admin@test.demo', name: 'Synthetic Review Admin', role: 'admin', password });
const visit = id();
store.run('INSERT INTO care VALUES(?,?)', patient, doctor);
store.run("INSERT INTO visits(id,patient,staff,at,status) VALUES(?,?,?,?,'completed')", visit, patient, doctor, Date.now());
store.run("INSERT INTO settings VALUES('clinicName','Synthetic Review Acceptance Clinic')");
store.run("INSERT INTO settings VALUES('synthetic','true')");

const api = createApi({ store, origins: ['http://localhost:8080'], renderDocument: renderEnglishPdf, paymentProvider: simulatedPaymentProvider() });
const stop = startWorkers(store, { directory: resolve(directory, 'backups'), key: randomBytes(32).toString('hex'), renderDocument: renderEnglishPdf });
await new Promise(r => api.listen(8787, '127.0.0.1', r));

const base = 'http://127.0.0.1:8787';
async function call(token, path, body) {
  const response = await fetch(base + path, { method: body ? 'POST' : 'GET',
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' }, body: body ? JSON.stringify(body) : undefined });
  const json = await response.json();
  if (!response.ok) throw new Error(`${path}: ${response.status} ${json.error}`);
  return json;
}
async function login(email) {
  const response = await fetch(base + '/api/login', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ email, password }) });
  return (await response.json()).token;
}
const [adminToken, doctorToken, patientToken] = await Promise.all(['admin', 'doctor', 'patient'].map(r => login(`${r}@test.demo`)));
await call(adminToken, '/api/reauthenticate', { password });
await call(doctorToken, '/api/reauthenticate', { password });
const template = await call(adminToken, '/api/templates', { type: 'sickLeaveCertificate', language: 'en', disclosure: 'employer', approved: true,
  reason: 'Synthetic acceptance approval only', wording: '{patientName} attended on {visitDate}. Leave from {startDate} to {endDate}.' });
for (const [startDate, endDate] of [['2026-11-29', '2026-12-01'], ['2026-12-02', '2026-12-02']]) {
  const request = await call(doctorToken, '/api/requests', { patientId: patient, visitId: visit, templateId: template.id, content: { startDate, endDate }, idempotencyKey: id() });
  let version = 1;
  for (const action of ['submit', 'approve', 'issue']) await call(doctorToken, `/api/requests/${request.id}/${action}`, { expectedVersion: version++, idempotencyKey: id() });
}
for (const reference of ['SIM-OK-25000-WEB', 'SIM-WAIT-WEB', 'SIM-DOWN-WEB']) {
  const invoice = await call(adminToken, '/api/invoices', { patientId: patient, description: `Synthetic consultation ${reference}`, amountFils: 25000, idempotencyKey: id() });
  await call(patientToken, `/api/invoices/${invoice.id}/online-payments`, { amountFils: 25000, reference, idempotencyKey: id() });
}
writeFileSync(resolve(directory, 'fixture.json'), JSON.stringify({ directory, patient, doctor, visit }));
console.log(`Synthetic review API ready on ${base}; data in ${directory}; fixed TEST password in this fixture source.`);
process.once('SIGINT', async () => { await stop(); api.close(() => { store.close(); process.exit(0); }); api.closeIdleConnections(); });
