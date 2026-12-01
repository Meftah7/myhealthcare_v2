// Shared-mode clinic directory, slots, consultations (draft → sign),
// prescriptions, pharmacy (dispense + stock) and dental chart.
//
// Authorization mirrors the local app: role/job sets the permission set,
// care relationships scope patient data, signed records are immutable and
// writes are versioned or idempotent. Nothing is reported as done before it
// is stored.
import { availableDoctorSlots } from './workspace_ops.mjs';
import { fields, id, requireThat, text } from './store.mjs';

const clinical = ['doctor', 'nurse', 'dentist'];
const signers = ['doctor', 'dentist'];
const outcomes = ['dispensed', 'partial', 'held', 'clarificationRequested'];
const kinds = ['observation', 'planned', 'completed'];

function iso(ms) { return ms == null ? null : new Date(ms).toISOString(); }
function isFdi(n) {
  const q = Math.floor(n / 10), t = n % 10;
  return Number.isInteger(n) && ((q >= 1 && q <= 4 && t >= 1 && t <= 8) || (q >= 5 && q <= 8 && t >= 1 && t <= 5));
}
function meds(value) {
  requireThat(Array.isArray(value) && value.length <= 30, 400, 'Invalid medications.');
  return value.map(m => {
    requireThat(m && typeof m === 'object', 400, 'Invalid medication.');
    requireThat(m.orderedUnits==null||Number.isInteger(m.orderedUnits)&&m.orderedUnits>0,400,'Ordered quantity must be positive whole units.');
    return { name: text(m.name, 200), dose: m.dose == null ? null : text(m.dose, 100),
      frequency: m.frequency == null ? null : text(m.frequency, 100),orderedUnits:m.orderedUnits??null };
  });
}

/** Returns a result for a handled route, or `undefined` to fall through. */
export function clinicalOps({ store, now, path, method, url, body, actor, issueCompletedVisitReport }) {
  const job = actor.role === 'staff' ? actor.job : null;
  const hasCare = patient => { if(!clinical.includes(job))return false;try{store.patientAccess(actor,patient);return true;}catch(error){if(error.status===403)return false;throw error;} };
  const safeStaff = u => ({ id: u.id, fullName: u.name, job: u.job, departmentId: u.department, specialty: u.specialty });

  // ---- directory ------------------------------------------------------------
  if (path === '/api/departments' && method === 'GET') {
    return store.all('SELECT id,name,description FROM departments ORDER BY name');
  }
  if (path === '/api/clinicians' && method === 'GET') {
    const dept = url.searchParams.get('departmentId');
    return store.all(`SELECT * FROM users WHERE role='staff' AND active=1 AND job IN ('doctor','dentist')
      ${dept ? 'AND department=?' : ''} ORDER BY name`, ...(dept ? [dept] : [])).map(safeStaff);
  }
  if (path === '/api/staff' && method === 'GET') {
    requireThat(actor.role !== 'patient', 403, 'Staff directory is for staff.');
    return store.all("SELECT * FROM users WHERE role='staff' AND active=1 ORDER BY name").map(safeStaff);
  }
  if (path === '/api/slots' && method === 'GET') {
    const staffId = text(url.searchParams.get('staffId'), 128), day = text(url.searchParams.get('day'), 10);
    requireThat(/^\d{4}-\d{2}-\d{2}$/.test(day), 400, 'Use YYYY-MM-DD.');
    return availableDoctorSlots(store,staffId,day,now());
  }
  if (path === '/api/patients' && method === 'GET') {
    const q = `%${(url.searchParams.get('query') ?? '').trim().toLowerCase()}%`;
    const desk = actor.role === 'admin' || job === 'receptionist';
    requireThat(desk || clinical.includes(job), 403, 'Patient search is for clinicians and the front desk.');
    const limit=Number(url.searchParams.get('limit')??50),offset=Number(url.searchParams.get('offset')??0);
    requireThat(Number.isInteger(limit)&&limit>0&&limit<=200&&Number.isInteger(offset)&&offset>=0,400,'Invalid page.');
    const rows = desk
      ? store.all("SELECT * FROM users WHERE role='patient' AND (lower(name) LIKE ? OR lower(email) LIKE ? OR national_id LIKE ?) ORDER BY name,id LIMIT ? OFFSET ?", q, q,q,limit,offset)
      : store.all(`SELECT users.* FROM users WHERE users.role='patient' AND (
          EXISTS(SELECT 1 FROM care WHERE care.patient=users.id AND care.staff=?) OR
          EXISTS(SELECT 1 FROM appointments a WHERE a.patient=users.id AND a.staff=?) OR
          EXISTS(SELECT 1 FROM encounter_participants ep JOIN appointments a ON a.id=ep.appointment WHERE a.patient=users.id AND ep.staff=?))
          AND (lower(users.name) LIKE ? OR lower(users.email) LIKE ?) ORDER BY users.name,users.id LIMIT ? OFFSET ?`, actor.id,actor.id,actor.id,q,q,limit,offset);
    return rows.map(u => store.safeUser(u));
  }

  const onePatient = /^\/api\/patients\/([^/]+)$/.exec(path);
  if (onePatient && method === 'GET') {
    const desk = actor.role === 'admin' || job === 'receptionist';
    const p = store.get("SELECT * FROM users WHERE id=? AND role='patient'", onePatient[1]);
    requireThat(p, 404, 'Patient unavailable.');
    requireThat(actor.id === p.id || desk || (clinical.includes(job) && hasCare(p.id)) || job === 'pharmacist',
      403, 'Patient access denied.');
    return store.safeUser(p);
  }

  // ---- consultations ------------------------------------------------------
  const enc = /^\/api\/encounters\/([^/]+)(?:\/(draft|finalize|start))?$/.exec(path);
  if (enc) {
    const [, appointmentId, action] = enc;
    const appt = () => {
      const a = store.get('SELECT * FROM appointments WHERE id=?', appointmentId);
      requireThat(a, 404, 'Appointment unavailable.');
      requireThat(clinical.includes(job) && (a.staff === actor.id || hasCare(a.patient)), 403, 'Consultation access denied.');
      return a;
    };
    if (!action && method === 'GET') {
      const a = appt();
      const draft = store.get('SELECT * FROM encounter_drafts WHERE appointment=?', a.id);
      const signed = store.get('SELECT * FROM signed_notes WHERE appointment=?', a.id);
      return { appointmentId: a.id, status: a.status,
        draft: draft && { note: draft.note, meds: JSON.parse(draft.meds), version: draft.version, updatedAt: iso(draft.updated), authorId: draft.author },
        signed: signed && { note: signed.note, outcome: signed.outcome, signerId: signed.signer, signedAt: iso(signed.signed_at) } };
    }
    if (action === 'start' && method === 'POST') {
      fields(body, ['expectedVersion']);
      return store.transaction(() => {
        const a = appt();
        requireThat(a.staff === actor.id && signers.includes(job), 403, 'Only the booked clinician can start this visit.');
        if (a.status === 'inProgress') return { id: a.id, status: a.status, version: a.version };
        requireThat(a.version === body.expectedVersion, 409, 'Changed by another user. Reload before saving.');
        requireThat(['booked', 'checkedIn'].includes(a.status), 409, 'This visit cannot be started.');
        // Clinic days are UTC+3. A visit never starts before its own day.
        const clinicDay = at => Math.floor((at + 10800000) / 86400000);
        requireThat(clinicDay(a.start) <= clinicDay(now()), 409,
          'This visit is booked for a later day. It can start on that day.');
        store.run("UPDATE appointments SET status='inProgress',version=version+1 WHERE id=?", a.id);
        store.audit(actor.id, 'encounter.started', a.id);
        const u = store.get('SELECT * FROM appointments WHERE id=?', a.id);
        return { id: u.id, status: u.status, version: u.version };
      });
    }
    if (action === 'draft' && method === 'POST') {
      fields(body, ['note', 'meds', 'expectedVersion']);
      requireThat(typeof body.note === 'string' && body.note.length <= 20000, 400, 'Invalid note.');
      const note = body.note;
      const list = meds(body.meds);
      return store.transaction(() => {
        const a = appt();
        requireThat(a.status === 'inProgress', 409, 'Start the visit before writing the note.');
        requireThat(!store.get('SELECT 1 FROM signed_notes WHERE appointment=?', a.id), 409, 'This note is already signed.');
        const prior = store.get('SELECT * FROM encounter_drafts WHERE appointment=?', a.id);
        if (prior) {
          requireThat(prior.version === body.expectedVersion, 409, 'The draft changed elsewhere. Reload it.');
          store.run('UPDATE encounter_drafts SET note=?,meds=?,author=?,updated=?,version=version+1 WHERE appointment=?',
            note, JSON.stringify(list), actor.id, now(), a.id);
        } else {
          store.run('INSERT INTO encounter_drafts(appointment,patient,author,note,meds,updated) VALUES(?,?,?,?,?,?)',
            a.id, a.patient, actor.id, note, JSON.stringify(list), now());
        }
        const d = store.get('SELECT * FROM encounter_drafts WHERE appointment=?', a.id);
        return { note: d.note, meds: JSON.parse(d.meds), version: d.version, updatedAt: iso(d.updated), authorId: d.author };
      });
    }
    if (action === 'finalize' && method === 'POST') {
      fields(body, ['note', 'meds', 'outcome', 'idempotencyKey']);
      const list = meds(body.meds);
      requireThat(typeof body.note === 'string' && body.note.length <= 20000, 400, 'Invalid note.');
      return store.transaction(() => store.retry(actor.id, body.idempotencyKey, { path, body }, () => {
        const a = appt();
        requireThat(a.staff === actor.id && signers.includes(job), 403, 'Only the booked doctor or dentist can sign.');
        const existing = store.get('SELECT * FROM signed_notes WHERE appointment=?', a.id);
        if (a.status === 'completed' && existing) {
          const prescriptions = store.get('SELECT COUNT(*) n FROM prescriptions WHERE appointment=? AND patient=? AND prescriber=?', a.id, a.patient, actor.id).n;
          return { appointmentId: a.id, signerId: existing.signer, signedAt: iso(existing.signed_at), prescriptions };
        }
        requireThat(a.status === 'inProgress', 409, 'Start the visit before signing.');
        requireThat(body.note.trim() || list.length, 400, 'Add a note or medication before signing.');
        requireThat(!store.get('SELECT 1 FROM signed_notes WHERE appointment=?', a.id), 409, 'This note is already signed.');
        const signed = { note: body.note, outcome: body.outcome == null ? null : text(body.outcome, 2000), at: now() };
        store.run('INSERT INTO signed_notes(appointment,patient,signer,note,outcome,signed_at) VALUES(?,?,?,?,?,?)',
          a.id, a.patient, actor.id, signed.note, signed.outcome, signed.at);
        for (const m of list) {
          store.run('INSERT INTO prescriptions(id,patient,prescriber,appointment,name,dose,frequency,start,issued_at,ordered_units) VALUES(?,?,?,?,?,?,?,?,?,?)',
            id(), a.patient, actor.id, a.id, m.name, m.dose, m.frequency, now(), now(),m.orderedUnits);
        }
        store.run('DELETE FROM encounter_drafts WHERE appointment=?', a.id);
        store.run("UPDATE appointments SET status='completed',completed_at=?,version=version+1 WHERE id=?", now(), a.id);
        store.run("INSERT OR IGNORE INTO visits(id,patient,staff,at,status) VALUES(?,?,?,?,'completed')",a.id,a.patient,a.staff,a.start);
        issueCompletedVisitReport(actor, a, signed);
        store.audit(actor.id, 'encounter.signed', a.id);
        return { appointmentId: a.id, signerId: actor.id, signedAt: iso(signed.at), prescriptions: list.length };
      }));
    }
  }

  // ---- Patient-visible signed encounter notes ----------------------------
  const record = /^\/api\/clinical-records(?:\/([^/]+))?$/.exec(path);
  if (record && method === 'GET') {
    const visible = (row) => ({
      id: 'rec_note_' + row.appointment,
      appointmentId: row.appointment,
      patientId: row.patient,
      authorStaffId: row.signer,
      body: row.note,
      outcome: row.outcome,
      occurredAt: iso(row.start),
      createdAt: iso(row.signed_at),
    });
    const select = "SELECT n.*,a.start FROM signed_notes n JOIN appointments a ON a.id=n.appointment AND a.patient=n.patient WHERE a.status='completed'";
    if (record[1]) {
      requireThat(record[1].startsWith('rec_note_'), 404, 'Record unavailable.');
      const row = store.get(select + ' AND n.appointment=?', record[1].slice('rec_note_'.length));
      requireThat(row, 404, 'Record unavailable.');
      store.patientAccess(actor, row.patient);
      return visible(row);
    }
    const patientId = text(url.searchParams.get('patientId'), 128);
    store.patientAccess(actor, patientId);
    const offset = Number(url.searchParams.get('offset') ?? 0), limit = Number(url.searchParams.get('limit') ?? 50);
    requireThat(Number.isSafeInteger(offset) && offset >= 0 && Number.isSafeInteger(limit) && limit > 0 && limit <= 200, 400, 'Invalid page.');
    const visit = url.searchParams.get('appointmentId');
    if (visit) {
      requireThat(store.get('SELECT 1 FROM appointments WHERE id=? AND patient=?', visit, patientId), 404, 'Appointment unavailable.');
    }
    const rows = store.all(select + ' AND n.patient=?' + (visit ? ' AND n.appointment=?' : '') +
      ' ORDER BY a.start DESC,n.appointment LIMIT ? OFFSET ?', patientId, ...(visit ? [visit] : []), limit + 1, offset);
    return { items: rows.slice(0, limit).map(visible), hasMore: rows.length > limit };
  }

  // ---- prescriptions and pharmacy -------------------------------------------
  if (path === '/api/prescriptions' && method === 'GET') {
    const patientId = text(url.searchParams.get('patientId'), 128);
    requireThat(actor.id === patientId || (clinical.includes(job) && hasCare(patientId)) || job === 'pharmacist',
      403, 'Prescription access denied.');
    return store.all(`SELECT p.*, u.name prescriberName FROM prescriptions p JOIN users u ON u.id=p.prescriber
      WHERE p.patient=? ORDER BY p.start DESC`, patientId).map(p => ({ id: p.id, patientId: p.patient,
      prescriberId: p.prescriber, prescriberName: p.prescriberName, appointmentId: p.appointment, name: p.name,
      dose: p.dose, frequency: p.frequency, orderedUnits:p.ordered_units, startDate: iso(p.start), isActive: !!p.active }));
  }
  if (path === '/api/pharmacy/queue' && method === 'GET') {
    requireThat(job === 'pharmacist', 403, 'Pharmacy access required.');
    return store.all(`SELECT p.*, pt.name patientName, pr.name prescriberName,
        (SELECT outcome FROM dispenses d WHERE d.prescription=p.id ORDER BY at DESC, rowid DESC LIMIT 1) lastOutcome,
        (SELECT at FROM dispenses d WHERE d.prescription=p.id ORDER BY at DESC, rowid DESC LIMIT 1) lastAt
      FROM prescriptions p JOIN users pt ON pt.id=p.patient JOIN users pr ON pr.id=p.prescriber
      WHERE p.active=1 AND EXISTS(SELECT 1 FROM signed_notes s WHERE s.appointment=p.appointment AND s.patient=p.patient AND s.signer=p.prescriber) ORDER BY p.start DESC LIMIT 100`).map(p => ({ medicationId: p.id, patientId: p.patient,
      patientName: p.patientName, prescriberName: p.prescriberName, name: p.name, dose: p.dose, frequency: p.frequency,
      startDate: iso(p.start), lastOutcome: p.lastOutcome, lastOutcomeAt: iso(p.lastAt),
      clarificationPending: !!store.get('SELECT 1 FROM medication_clarifications WHERE prescription=? AND resolved_at IS NULL',p.id),orderedUnits:p.ordered_units }));
  }
  if (path === '/api/pharmacy/dispense' && method === 'POST') {
    fields(body, ['prescriptionId', 'outcome', 'patientVerified', 'quantity', 'batch', 'expiry', 'note', 'stockId', 'units', 'idempotencyKey']);
    requireThat(job === 'pharmacist', 403, 'Pharmacy access required.');
    requireThat(body.patientVerified === true, 400, "Verify the patient's identity against the order first.");
    requireThat(outcomes.includes(body.outcome), 400, 'Invalid outcome.');
    const supplying = ['dispensed', 'partial'].includes(body.outcome);
    if (supplying) requireThat(typeof body.quantity === 'string' && body.quantity.trim(), 400, 'Enter the quantity supplied.');
    if (body.outcome !== 'dispensed') requireThat(typeof body.note === 'string' && body.note.trim(), 400, 'Record the reason.');
    return store.transaction(() => store.retry(actor.id, body.idempotencyKey, { path, body }, () => {
      const p = store.get('SELECT * FROM prescriptions WHERE id=?', text(body.prescriptionId, 128));
      requireThat(p && p.active, 409, 'This order is no longer active.');
      requireThat(store.get('SELECT 1 FROM signed_notes WHERE appointment=? AND patient=? AND signer=?',p.appointment,p.patient,p.prescriber),409,'Only a signed, prescriber-attributed order can be reviewed.');
      if(supplying)requireThat(!store.get('SELECT 1 FROM medication_clarifications WHERE prescription=? AND resolved_at IS NULL',p.id),409,'The responsible prescriber must resolve the outstanding clarification before supply.');
      requireThat(!store.get("SELECT 1 FROM dispenses WHERE prescription=? AND outcome='dispensed'", p.id), 409, 'This order has already been fully dispensed.');
      if(supplying)requireThat(body.stockId,400,'Choose a recorded stock batch before supplying medication.');
      let batch = body.batch ?? null, expiry = body.expiry ? Date.parse(body.expiry) : null, stockId = null, units = null;
      requireThat(supplying || !body.stockId,400,'A hold or clarification cannot consume stock.');
      if(supplying&&p.ordered_units!=null){const used=store.get("SELECT COALESCE(SUM(units),0) n FROM dispenses WHERE prescription=? AND outcome IN ('partial','dispensed')",p.id).n;requireThat(Number.isInteger(body.units)&&body.units>0&&used+body.units<=p.ordered_units,409,'Supply exceeds the remaining ordered units.');requireThat(body.stockId,400,'Choose the recorded stock batch for this supply.');}
      if (body.stockId) {
        units = body.units;
        requireThat(Number.isInteger(units) && units > 0, 400, 'Enter how many units leave the batch.');
        const st = store.get('SELECT * FROM stock WHERE id=?', text(body.stockId, 128));
        requireThat(st, 409, 'That stock batch no longer exists.');
        requireThat(st.item.trim().toLowerCase()===p.name.trim().toLowerCase(),400,'The selected stock item does not match the signed order.');
        requireThat(st.expiry > now(), 400, 'This batch has expired.');
        requireThat(st.quantity >= units, 409, `Only ${st.quantity} ${st.unit} left in batch ${st.batch}.`);
        store.run('UPDATE stock SET quantity=quantity-?,version=version+1 WHERE id=? AND version=?', units, st.id, st.version);
        batch = st.batch; expiry = st.expiry; stockId = st.id;
      } else if (supplying && expiry != null) {
        requireThat(Number.isFinite(expiry) && expiry > now(), 400, 'This batch has expired.');
      }
      store.run('INSERT INTO dispenses(id,prescription,patient,pharmacist,outcome,quantity,batch,expiry,note,stock,units,at) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)',
        id(), p.id, p.patient, actor.id, body.outcome, body.quantity ?? null, batch, expiry, body.note ?? null, stockId, units, now());
      if(body.outcome==='clarificationRequested')store.run('INSERT INTO medication_clarifications(id,prescription,requested_by,question,requested_at) VALUES(?,?,?,?,?)',id(),p.id,actor.id,text(body.note,4000),now());
      store.audit(actor.id, `pharmacy.${body.outcome}`, p.id);
      return { recordedAt: iso(now()) };
    }));
  }
  if (path === '/api/pharmacy/stock' && method === 'GET') {
    requireThat(job === 'pharmacist', 403, 'Pharmacy access required.');
    return store.all('SELECT * FROM stock ORDER BY expiry').map(s => ({ id: s.id, itemName: s.item, batch: s.batch,
      expiry: iso(s.expiry), quantity: s.quantity, unit: s.unit, receivedAt: iso(s.received_at), version: s.version }));
  }
  if (path === '/api/pharmacy/stock' && method === 'POST') {
    fields(body, ['itemName', 'batch', 'expiry', 'quantity', 'unit', 'idempotencyKey']);
    requireThat(job === 'pharmacist', 403, 'Pharmacy access required.');
    const item = text(body.itemName, 200), batch = text(body.batch, 80), expiry = Date.parse(body.expiry);
    requireThat(Number.isInteger(body.quantity) && body.quantity > 0 && body.quantity <= 100000, 400, 'Enter a quantity from 1 to 100000.');
    requireThat(Number.isFinite(expiry) && expiry > now(), 400, 'This batch has already expired.');
    return store.transaction(() => store.retry(actor.id, body.idempotencyKey, { path, body }, () => {
      const stockId = id();
      store.run('INSERT INTO stock(id,item,batch,expiry,quantity,unit,received_by,received_at) VALUES(?,?,?,?,?,?,?,?)',
        stockId, item, batch, expiry, body.quantity, body.unit ? text(body.unit, 40) : 'units', actor.id, now());
      store.audit(actor.id, 'pharmacy.stock_received', stockId);
      const s = store.get('SELECT * FROM stock WHERE id=?', stockId);
      return { id: s.id, itemName: s.item, batch: s.batch, expiry: iso(s.expiry), quantity: s.quantity, unit: s.unit, receivedAt: iso(s.received_at), version: s.version };
    }));
  }

  // ---- dental chart -------------------------------------------------------------
  if (path === '/api/dental' && method === 'GET') {
    const patientId = text(url.searchParams.get('patientId'), 128);
    requireThat(clinical.includes(job) && hasCare(patientId), 403, 'Dental chart access denied.');
    return store.all('SELECT * FROM dental WHERE patient=? ORDER BY at, rowid', patientId).map(e => ({ id: e.id,
      patientId: e.patient, appointmentId: e.appointment, tooth: e.tooth, kind: e.kind, surface: e.surface,
      note: e.note, fulfilsId: e.fulfils, authorId: e.author, createdAt: iso(e.at) }));
  }
  if (path === '/api/dental' && method === 'POST') {
    fields(body, ['patientId', 'appointmentId', 'tooth', 'kind', 'surface', 'note', 'fulfilsId', 'idempotencyKey']);
    const patientId = text(body.patientId, 128);
    requireThat(job === 'dentist' && hasCare(patientId), 403, 'Only a dentist with a care relationship can chart.');
    requireThat(isFdi(body.tooth), 400, 'Choose a valid FDI tooth number.');
    requireThat(kinds.includes(body.kind), 400, 'Invalid entry kind.');
    const note = text(body.note, 1000);
    return store.transaction(() => store.retry(actor.id, body.idempotencyKey, { path, body }, () => {
      const a = store.get('SELECT * FROM appointments WHERE id=?', text(body.appointmentId, 128));
      requireThat(a && a.patient === patientId && a.status !== 'cancelled', 400, "Choose one of this patient's visits.");
      if (body.fulfilsId) {
        const plan = store.get('SELECT * FROM dental WHERE id=?', body.fulfilsId);
        requireThat(plan && plan.patient === patientId && plan.tooth === body.tooth && plan.kind === 'planned' && body.kind === 'completed',
          400, 'A completed entry can only fulfil a planned treatment on the same tooth.');
      }
      const entryId = id();
      store.run('INSERT INTO dental(id,patient,appointment,tooth,kind,surface,note,fulfils,author,at) VALUES(?,?,?,?,?,?,?,?,?,?)',
        entryId, patientId, a.id, body.tooth, body.kind, body.surface ? text(body.surface, 20) : null, note,
        body.fulfilsId ?? null, actor.id, now());
      store.audit(actor.id, `dental.${body.kind}`, entryId);
      const e = store.get('SELECT * FROM dental WHERE id=?', entryId);
      return { id: e.id, patientId: e.patient, appointmentId: e.appointment, tooth: e.tooth, kind: e.kind,
        surface: e.surface, note: e.note, fulfilsId: e.fulfils, authorId: e.author, createdAt: iso(e.at) };
    }));
  }
  return undefined;
}
