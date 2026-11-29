import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { randomBytes } from 'node:crypto';
import { Store, id } from './store.mjs';
import { createApi } from './server.mjs';
import { renderEnglishPdf, renderPending } from './workers.mjs';
import { simulatedPaymentProvider } from './review_ops.mjs';

const password = 'Synthetic-Test-Password-2026!';

async function fixture(t, options = {}) {
  const directory = mkdtempSync(join(tmpdir(), 'myhealth-review-test-'));
  let clock = Date.now();
  const store = new Store({ directory: join(directory, 'data'), fileKey: randomBytes(32).toString('hex'), now: () => clock });
  const users = {
    patient: store.addUser({ email: 'patient@test.demo', name: 'Synthetic Review Patient', role: 'patient', password }),
    other: store.addUser({ email: 'other@test.demo', name: 'Other Synthetic Patient', role: 'patient', password }),
    doctor: store.addUser({ email: 'doctor@test.demo', name: 'Synthetic Issuing Doctor', role: 'staff', job: 'doctor', password, credentialUntil: clock + 86400000 }),
    unrelated: store.addUser({ email: 'unrelated@test.demo', name: 'Unrelated Doctor', role: 'staff', job: 'doctor', password, credentialUntil: clock + 86400000 }),
    desk: store.addUser({ email: 'desk@test.demo', name: 'Synthetic Receptionist', role: 'staff', job: 'receptionist', password }),
    admin: store.addUser({ email: 'admin@test.demo', name: 'Synthetic Reviewer One', role: 'admin', password }),
    admin2: store.addUser({ email: 'admin2@test.demo', name: 'Synthetic Reviewer Two', role: 'admin', password }),
  };
  store.run('INSERT INTO care VALUES(?,?)', users.patient, users.doctor);
  const visit = id();
  store.run("INSERT INTO visits(id,patient,staff,at,status) VALUES(?,?,?,?,'completed')", visit, users.patient, users.doctor, clock);
  store.run("INSERT INTO settings VALUES('clinicName','Synthetic Review Clinic')");
  const server = createApi({ store, origins: [], renderDocument: renderEnglishPdf, ...options });
  await new Promise(r => server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${server.address().port}`;
  async function request(path, { method = 'GET', body, token } = {}) {
    const response = await fetch(base + path, { method, headers: { ...(token ? { Authorization: `Bearer ${token}` } : {}),
      ...(body ? { 'Content-Type': 'application/json' } : {}) }, body: body ? JSON.stringify(body) : undefined });
    return { status: response.status, body: response.headers.get('content-type')?.includes('json') ? await response.json() : Buffer.from(await response.arrayBuffer()) };
  }
  const clients = {};
  for (const role of Object.keys(users)) {
    const login = await request('/api/login', { method: 'POST', body: { email: `${role}@test.demo`, password } });
    assert.equal(login.status, 200);
    clients[role] = (path, args = {}) => request(path, { ...args, token: login.body.token });
  }
  t.after(async () => { await new Promise(r => { server.close(r); server.closeAllConnections(); }); store.close(); rmSync(directory, { recursive: true, force: true }); });
  return { store, request, clients, users, visit, advance: ms => { clock += ms; } };
}

async function issueSickLeave(f, { startDate = '2026-11-02', endDate = '2026-11-04' } = {}) {
  const template = await f.clients.admin('/api/templates', { method: 'POST', body: {
    type: 'sickLeaveCertificate', language: 'en', disclosure: 'employer', approved: true, reason: 'Synthetic test approval only',
    wording: '{patientName} attended on {visitDate}. Leave from {startDate} to {endDate}.' } });
  // Template approval requires a fresh password confirmation.
  assert.equal(template.status, 200, JSON.stringify(template.body));
  const prepared = await f.clients.doctor('/api/requests', { method: 'POST', body: {
    patientId: f.users.patient, visitId: f.visit, templateId: template.body.id, content: { startDate, endDate }, idempotencyKey: id() } });
  assert.equal(prepared.status, 200);
  const requestId = prepared.body.id;
  for (const [action, version] of [['submit', 1], ['approve', 2], ['issue', 3]]) {
    const step = await f.clients.doctor(`/api/requests/${requestId}/${action}`, { method: 'POST', body: { expectedVersion: version, idempotencyKey: id() } });
    assert.equal(step.status, 200, JSON.stringify(step.body));
    if (action === 'issue') return step.body;
  }
}

async function reauthenticate(f, ...roles) {
  for (const role of roles) assert.equal((await f.clients[role]('/api/reauthenticate', { method: 'POST', body: { password } })).status, 200);
}

const pending = async f => (await f.clients.admin('/api/sick-leave-reviews?view=pending')).body;

test('only administrators can read the sick-leave queue, preview a document or decide', async t => {
  const f = await fixture(t);
  await reauthenticate(f, 'admin', 'doctor');
  const document = await issueSickLeave(f);
  assert.equal((await f.request('/api/sick-leave-reviews')).status, 401);
  for (const role of ['patient', 'other', 'doctor', 'unrelated', 'desk']) {
    assert.equal((await f.clients[role]('/api/sick-leave-reviews')).status, 403, role);
    assert.equal((await f.clients[role](`/api/sick-leave-reviews/${document.id}/pdf`)).status, 403, role);
    const decided = await f.clients[role](`/api/sick-leave-reviews/${document.id}/decision`, { method: 'POST',
      body: { decision: 'confirm', expectedVersion: document.version, idempotencyKey: id() } });
    assert.equal(decided.status, 403, role);
  }
  assert.equal(f.store.get('SELECT count(*) n FROM sick_leave_reviews').n, 0);
  assert.equal((await pending(f)).length, 1);
});

test('the queue lists issued certificates with patient, issuer, issue and leave dates; preview serves the issued PDF', async t => {
  const f = await fixture(t);
  await reauthenticate(f, 'admin', 'doctor');
  const document = await issueSickLeave(f);
  const [item] = await pending(f);
  assert.equal(item.id, document.id);
  assert.equal(item.patientName, 'Synthetic Review Patient');
  assert.equal(item.issuerName, 'Synthetic Issuing Doctor');
  assert.equal(item.startDate, '2026-11-02'); assert.equal(item.endDate, '2026-11-04');
  assert.equal(item.status, 'pending'); assert.equal(item.pdfReady, false); assert.ok(item.issuedAt);
  // Not rendered yet: rendered on demand from the immutable snapshot.
  const first = await f.clients.admin(`/api/sick-leave-reviews/${document.id}/pdf`);
  assert.equal(first.status, 200); assert.equal(first.body.subarray(0, 5).toString(), '%PDF-');
  assert.match(first.body.toString(), /Synthetic Review Patient attended on .* Leave from 2026-11-02 to 2026-11-04/);
  // Once the worker stored the issued PDF, exactly those bytes are served.
  await renderPending(f.store, renderEnglishPdf);
  const stored = f.store.get('SELECT * FROM documents WHERE id=?', document.id);
  assert.equal(stored.render, 'ready');
  const second = await f.clients.admin(`/api/sick-leave-reviews/${document.id}/pdf`);
  assert.deepEqual(second.body, f.store.readFile(stored.file_id));
  assert.ok(f.store.get("SELECT 1 FROM audit WHERE action='sickLeave.reviewPreviewed' AND entity=?", document.id));
});

test('preview explains renderer failures without losing the request', async t => {
  const missing = await fixture(t, { renderDocument: undefined });
  await reauthenticate(missing, 'admin', 'doctor');
  const a = await issueSickLeave(missing);
  const unavailable = await missing.clients.admin(`/api/sick-leave-reviews/${a.id}/pdf`);
  assert.equal(unavailable.status, 503); assert.match(unavailable.body.error, /renderer is not configured/);
  const broken = await fixture(t, { renderDocument: async () => { throw new Error('font crash'); } });
  await reauthenticate(broken, 'admin', 'doctor');
  const b = await issueSickLeave(broken);
  const failed = await broken.clients.admin(`/api/sick-leave-reviews/${b.id}/pdf`);
  assert.equal(failed.status, 502); assert.match(failed.body.error, /Try again/);
  assert.equal((await pending(broken)).length, 1);
});

test('confirming records reviewer and time once, keeps the issued document and the patient copy', async t => {
  const f = await fixture(t);
  await reauthenticate(f, 'admin', 'doctor');
  const document = await issueSickLeave(f);
  const before = f.store.get('SELECT * FROM documents WHERE id=?', document.id);
  const path = `/api/sick-leave-reviews/${document.id}/decision`;
  const stale = await f.clients.admin(path, { method: 'POST', body: { decision: 'confirm', expectedVersion: document.version + 1, idempotencyKey: id() } });
  assert.equal(stale.status, 409); assert.match(stale.body.error, /changed/);
  const body = { decision: 'confirm', expectedVersion: document.version, idempotencyKey: id() };
  const confirmed = await f.clients.admin(path, { method: 'POST', body });
  assert.equal(confirmed.status, 200);
  assert.equal(confirmed.body.status, 'confirmed'); assert.equal(confirmed.body.reviewerName, 'Synthetic Reviewer One'); assert.ok(confirmed.body.reviewedAt);
  // A retry after a lost response returns the same committed decision.
  const retried = await f.clients.admin(path, { method: 'POST', body });
  assert.equal(retried.status, 200); assert.deepEqual(retried.body, confirmed.body);
  const again = await f.clients.admin2(path, { method: 'POST', body: { ...body, idempotencyKey: id() } });
  assert.equal(again.status, 409); assert.match(again.body.error, /already confirmed by Synthetic Reviewer One/);
  assert.equal(f.store.get('SELECT count(*) n FROM sick_leave_reviews').n, 1);
  assert.deepEqual((await pending(f)), []);
  const history = (await f.clients.admin('/api/sick-leave-reviews?view=history')).body;
  assert.equal(history.length, 1); assert.equal(history[0].status, 'confirmed');
  assert.deepEqual(f.store.get('SELECT * FROM documents WHERE id=?', document.id), before);
  const patientCopy = await f.clients.patient(`/api/documents?patientId=${f.users.patient}`);
  assert.equal(patientCopy.body[0].validity, 'valid');
});

test('returning for correction needs a reason, tells the issuer and keeps the document', async t => {
  const f = await fixture(t);
  await reauthenticate(f, 'admin', 'doctor');
  const document = await issueSickLeave(f);
  const path = `/api/sick-leave-reviews/${document.id}/decision`;
  for (const reason of [undefined, '', '   ']) {
    const refused = await f.clients.admin(path, { method: 'POST', body: { decision: 'return', reason, expectedVersion: document.version, idempotencyKey: id() } });
    assert.equal(refused.status, 400); assert.match(refused.body.error, /reason/);
  }
  const returned = await f.clients.admin(path, { method: 'POST', body: { decision: 'return', reason: 'End date is before the visit date.', expectedVersion: document.version, idempotencyKey: id() } });
  assert.equal(returned.status, 200);
  assert.equal(returned.body.status, 'returned'); assert.equal(returned.body.reason, 'End date is before the visit date.');
  const notes = (await f.clients.doctor('/api/notifications')).body;
  assert.ok(notes.some(n => /returned for correction: End date is before the visit date\./.test(n.message)));
  assert.equal((await f.clients.unrelated('/api/notifications')).body.length, 0);
  assert.equal(f.store.get('SELECT validity FROM documents WHERE id=?', document.id).validity, 'valid');
  assert.ok(f.store.get("SELECT 1 FROM document_events WHERE target=? AND action='sickLeaveReturned'", document.id));
  assert.throws(() => f.store.run("UPDATE sick_leave_reviews SET decision='confirmed'"), /immutable review/);
});

test('two reviewers deciding at once produce exactly one decision; revoked documents leave the queue', async t => {
  const f = await fixture(t);
  await reauthenticate(f, 'admin', 'doctor');
  const document = await issueSickLeave(f);
  const path = `/api/sick-leave-reviews/${document.id}/decision`;
  const results = await Promise.all([
    f.clients.admin(path, { method: 'POST', body: { decision: 'confirm', expectedVersion: document.version, idempotencyKey: id() } }),
    f.clients.admin2(path, { method: 'POST', body: { decision: 'return', reason: 'Wrong dates', expectedVersion: document.version, idempotencyKey: id() } }),
  ]);
  assert.deepEqual(results.map(r => r.status).sort(), [200, 409]);
  assert.equal(f.store.get('SELECT count(*) n FROM sick_leave_reviews').n, 1);
  const second = await issueSickLeave(f, { startDate: '2026-11-10', endDate: '2026-11-10' });
  assert.equal((await pending(f)).length, 1);
  const revoked = await f.clients.doctor(`/api/documents/${second.id}/revoke`, { method: 'POST', body: { reason: 'Issued in error', expectedVersion: second.version } });
  assert.equal(revoked.status, 200);
  assert.equal((await pending(f)).length, 0);
  const late = await f.clients.admin(`/api/sick-leave-reviews/${second.id}/decision`, { method: 'POST', body: { decision: 'confirm', expectedVersion: second.version, idempotencyKey: id() } });
  assert.equal(late.status, 409);
  assert.equal((await f.clients.admin(`/api/sick-leave-reviews/${second.id}/pdf`)).status, 409);
});

// ---- online payments --------------------------------------------------------

async function invoice(f, amountFils = 25000) {
  const created = await f.clients.admin('/api/invoices', { method: 'POST', body: { patientId: f.users.patient, description: 'Synthetic consultation', amountFils, idempotencyKey: id() } });
  assert.equal(created.status, 200); return created.body;
}
const submit = (f, invoiceId, reference, amountFils = 25000, role = 'patient') =>
  f.clients[role](`/api/invoices/${invoiceId}/online-payments`, { method: 'POST', body: { amountFils, reference, idempotencyKey: id() } });
const ledger = (f, invoiceId) => f.store.all('SELECT * FROM payments WHERE invoice=?', invoiceId);

test('without a configured provider nothing can be submitted or verified, and the API says so', async t => {
  const f = await fixture(t);
  const bill = await invoice(f);
  assert.equal((await f.clients.admin('/api/health')).body.onlinePayments, 'notConfigured');
  const refused = await submit(f, bill.id, 'BANK-REF-0001');
  assert.equal(refused.status, 503); assert.match(refused.body.error, /not configured/);
  const list = await f.clients.admin('/api/online-payments');
  assert.equal(list.status, 200); assert.equal(list.body.verification, 'notConfigured'); assert.deepEqual(list.body.rows, []);
});

test('submissions are the patient\'s own; only administrators list and search them', async t => {
  const f = await fixture(t, { paymentProvider: simulatedPaymentProvider() });
  const bill = await invoice(f);
  assert.equal((await submit(f, bill.id, 'SIM-OK-25000-A', 25000, 'other')).status, 403);
  assert.equal((await submit(f, bill.id, 'SIM-OK-25000-A', 25000, 'admin')).status, 403);
  assert.equal((await submit(f, bill.id, 'SIM-OK-30000-A', 30000)).status, 400);
  assert.equal((await submit(f, bill.id, 'bad ref')).status, 400);
  const created = await submit(f, bill.id, 'SIM-OK-25000-A');
  assert.equal(created.status, 200); assert.equal(created.body.status, 'pending');
  assert.equal((await submit(f, bill.id, 'SIM-OK-25000-A')).status, 409);
  for (const role of ['patient', 'doctor', 'desk']) assert.equal((await f.clients[role]('/api/online-payments')).status, 403, role);
  const list = (await f.clients.admin('/api/online-payments')).body;
  assert.equal(list.verification, 'simulated'); assert.equal(list.rows.length, 1);
  const row = list.rows[0];
  assert.equal(row.patientName, 'Synthetic Review Patient'); assert.equal(row.invoiceAmountFils, 25000);
  assert.equal(row.amountFils, 25000); assert.equal(row.differenceFils, 0); assert.equal(row.reference, 'SIM-OK-25000-A');
  for (const query of ['synthetic review', bill.id.slice(0, 8), 'ok-25000']) {
    assert.equal((await f.clients.admin(`/api/online-payments?query=${encodeURIComponent(query)}`)).body.rows.length, 1, query);
  }
  assert.equal((await f.clients.admin('/api/online-payments?query=nobody')).body.rows.length, 0);
  assert.equal((await f.clients.admin('/api/online-payments?query=%25')).body.rows.length, 0);
});

test('confirming applies a settled provider outcome once, through retries and two reviewers', async t => {
  const f = await fixture(t, { paymentProvider: simulatedPaymentProvider() });
  const bill = await invoice(f);
  const submission = (await submit(f, bill.id, 'SIM-OK-25000-B')).body;
  const path = `/api/online-payments/${submission.id}/verify`;
  const body = { expectedVersion: submission.version, idempotencyKey: id() };
  const [first, second] = await Promise.all([
    f.clients.admin(path, { method: 'POST', body }),
    f.clients.admin2(path, { method: 'POST', body: { ...body, idempotencyKey: id() } }),
  ]);
  assert.equal(first.status, 200); assert.equal(second.status, 200);
  assert.deepEqual([first.body.status, second.body.status], ['confirmed', 'confirmed']);
  assert.equal(ledger(f, bill.id).length, 1);
  const [payment] = ledger(f, bill.id);
  assert.equal(payment.method, 'online'); assert.equal(payment.amount_fils, 25000);
  assert.equal(payment.external_reference, 'simulated:SIM-OK-25000-B');
  const retried = await f.clients.admin(path, { method: 'POST', body });
  assert.equal(retried.status, 200); assert.equal(retried.body.receiptReference, payment.id);
  assert.equal(ledger(f, bill.id).length, 1);
  const updated = (await f.clients.admin(`/api/invoices?patientId=${f.users.patient}`)).body.find(i => i.id === bill.id);
  assert.equal(updated.status, 'paid'); assert.equal(updated.paidFils, 25000);
  const history = (await f.clients.admin('/api/online-payments?view=history')).body.rows;
  assert.equal(history.length, 1); assert.equal(history[0].status, 'confirmed'); assert.equal(history[0].decidedByName.startsWith('Synthetic Reviewer'), true);
  assert.equal((await f.clients.admin('/api/online-payments')).body.rows.length, 0);
  assert.throws(() => f.store.run("INSERT INTO payments(id,invoice,amount_fils,method,recorded_by,at,external_reference) VALUES('x',?,1,'online',?,1,'simulated:SIM-OK-25000-B')", bill.id, f.users.admin), /UNIQUE/);
  // A reused key for a different submission is refused, never replayed.
  const other = (await submit(f, (await invoice(f)).id, 'SIM-OK-25000-C')).body;
  const reused = await f.clients.admin(`/api/online-payments/${other.id}/verify`, { method: 'POST', body: { expectedVersion: other.version, idempotencyKey: body.idempotencyKey } });
  assert.equal(reused.status, 409);
});

test('failed, unavailable, inconclusive and mismatched provider answers leave the invoice intact', async t => {
  const f = await fixture(t, { paymentProvider: simulatedPaymentProvider() });
  const verify = (s, key = id()) => f.clients.admin(`/api/online-payments/${s.id}/verify`, { method: 'POST', body: { expectedVersion: s.version, idempotencyKey: key } });
  const intact = async bill => {
    assert.equal(ledger(f, bill.id).length, 0);
    const current = (await f.clients.admin(`/api/invoices?patientId=${f.users.patient}`)).body.find(i => i.id === bill.id);
    assert.equal(current.status, 'outstanding'); assert.equal(current.paidFils, 0);
  };
  const failedBill = await invoice(f), failed = (await submit(f, failedBill.id, 'SIM-FAIL-001')).body;
  const rejected = await verify(failed);
  assert.equal(rejected.status, 200); assert.equal(rejected.body.status, 'rejected');
  await intact(failedBill);

  const downBill = await invoice(f), down = (await submit(f, downBill.id, 'SIM-DOWN-001')).body;
  const key = id();
  for (let attempt = 0; attempt < 2; attempt++) {
    const outage = await verify(down, key);
    assert.equal(outage.status, 503); assert.match(outage.body.error, /stays in To check/);
  }
  const afterOutage = (await f.clients.admin('/api/online-payments?query=SIM-DOWN')).body.rows[0];
  assert.equal(afterOutage.status, 'pending'); assert.equal(afterOutage.lastOutcome, 'unavailable'); assert.equal(afterOutage.version, down.version);
  await intact(downBill);

  const waitBill = await invoice(f), waiting = (await submit(f, waitBill.id, 'SIM-WAIT-001')).body;
  const inconclusive = await verify(waiting);
  assert.equal(inconclusive.status, 200); assert.equal(inconclusive.body.status, 'pending'); assert.equal(inconclusive.body.lastOutcome, 'inconclusive');
  await intact(waitBill);

  const mismatchBill = await invoice(f), mismatch = (await submit(f, mismatchBill.id, 'SIM-OK-500-X')).body;
  const mismatched = await verify(mismatch);
  assert.equal(mismatched.body.status, 'pending'); assert.equal(mismatched.body.lastOutcome, 'amountMismatch');
  await intact(mismatchBill);
  // Paid at the desk while the online submission waited: the desk receipt
  // stands and the settlement is not applied on top of it.
  const deskBill = await invoice(f), late = (await submit(f, deskBill.id, 'SIM-OK-25000-Y')).body;
  const desk = await f.clients.admin(`/api/invoices/${deskBill.id}/payments`, { method: 'POST', body: { amountFils: 25000, expectedVersion: deskBill.version, idempotencyKey: id() } });
  assert.equal(desk.status, 200); assert.equal(ledger(f, deskBill.id)[0].method, 'desk');
  const blocked = await verify(late);
  assert.equal(blocked.body.status, 'pending'); assert.equal(blocked.body.lastOutcome, 'exceedsBalance');
  assert.equal(ledger(f, deskBill.id).length, 1);
});
