// Test harness: a throwaway shared server with synthetic demo data on a
// random loopback port. Prints {"port":N} once listening; exits when stdin
// closes. Used by the Flutter end-to-end shared-mode test only.
// `node test_server.mjs <password> reviews` also configures the English PDF
// renderer, the simulated payment provider (test-only) and a completed visit
// with a credentialed doctor, for the admin review queue tests.
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { randomBytes } from 'node:crypto';
import { Store, id } from './store.mjs';
import { createApi } from './server.mjs';
import { renderEnglishPdf } from './workers.mjs';
import { simulatedPaymentProvider } from './review_ops.mjs';

const password = process.argv[2] ?? 'Synthetic-Test-Password-2026!';
const reviews = process.argv[3] === 'reviews';
const seeded = {};
const directory = mkdtempSync(join(tmpdir(), 'myhealth-e2e-'));
const store = new Store({ directory: join(directory, 'data'), fileKey: randomBytes(32).toString('hex') });
store.transaction(() => {
  const dept = id();
  store.run('INSERT INTO departments VALUES(?,?,?)', dept, 'Family Medicine', null);
  const patient = store.addUser({ email: 'patient@shared.demo', name: 'Synthetic Patient', role: 'patient', password });
  const doctor = store.addUser({ email: 'doctor@shared.demo', name: 'Synthetic Doctor', role: 'staff', job: 'doctor', password });
  store.addUser({ email: 'pharmacy@shared.demo', name: 'Synthetic Pharmacist', role: 'staff', job: 'pharmacist', password });
  store.addUser({ email: 'reception@shared.demo', name: 'Synthetic Receptionist', role: 'staff', job: 'receptionist', password });
  store.addUser({ email: 'admin@shared.demo', name: 'Synthetic Admin', role: 'admin', password });
  store.run('UPDATE users SET department=? WHERE id=?', dept, doctor);
  for (let weekday = 1; weekday <= 7; weekday++) {
    // Short slots, so a bookable one is left late in the day.
    store.run('INSERT INTO schedules(staff,weekday,start_min,end_min,slot_min) VALUES(?,?,?,?,?)', doctor, weekday, 0, 1440, 5);
  }
  if (reviews) {
    const visit = id();
    store.run('UPDATE users SET credential_until=? WHERE id=?', Date.now() + 86400000, doctor);
    store.run('INSERT INTO care VALUES(?,?)', patient, doctor);
    store.run("INSERT INTO visits(id,patient,staff,at,status) VALUES(?,?,?,?,'completed')", visit, patient, doctor, Date.now());
    store.run("INSERT INTO settings VALUES('clinicName','Synthetic Review Clinic')");
    Object.assign(seeded, { visit, patient, doctor });
  }
});
const server = createApi({ store, origins: [],
  ...(reviews ? { renderDocument: renderEnglishPdf, paymentProvider: simulatedPaymentProvider() } : {}) });
server.listen(0, '127.0.0.1', () => {
  process.stdout.write(JSON.stringify({ port: server.address().port, ...seeded }) + '\n');
});
process.stdin.on('end', () => {
  server.close(); server.closeAllConnections(); store.close();
  rmSync(directory, { recursive: true, force: true });
  process.exit(0);
});
process.stdin.resume();
