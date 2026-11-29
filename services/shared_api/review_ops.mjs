// Administrator review queues on the shared server.
//
// Sick-leave review: an issued sick-leave certificate is an immutable
// snapshot the issuing doctor signed; the patient already received it
// through in-app delivery. An administrator confirms the document or
// returns it for correction (with a reason the issuer is told). The review
// never changes the issued document or who can see it; a correction is the
// issuer's existing replacement flow, which supersedes it.
//
// Online payment verification: a patient submits the reference of a payment
// made through the configured provider. Confirming asks that provider what
// it settled; only a settled outcome for the same amount moves money in the
// ledger, once. Unavailable or inconclusive answers leave the submission
// pending. With no provider configured nothing can be verified, and the API
// says so instead of guessing.
import { ApiError, fields, id, requireThat, text } from './store.mjs';

const iso = ms => ms == null ? null : new Date(ms).toISOString();
const referencePattern = /^[A-Za-z0-9][A-Za-z0-9._-]{3,63}$/;

export function onlineVerification(paymentProvider) {
  if (!paymentProvider) return 'notConfigured';
  return paymentProvider.simulated ? 'simulated' : 'live';
}

export function reviewOps(context) {
  const { path } = context;
  if (path === '/api/sick-leave-reviews' || path.startsWith('/api/sick-leave-reviews/')) return sickLeaveReviews(context);
  if (path === '/api/online-payments' || path.startsWith('/api/online-payments/') ||
      /^\/api\/invoices\/[^/]+\/online-payments$/.test(path)) return onlinePayments(context);
  return undefined;
}

function administrator(actor) { requireThat(actor.role === 'admin', 403, 'Administrator access required.'); }

// ---- sick-leave review ----------------------------------------------------

function sickLeaveReviews({ store, now, path, method, url, body, actor, renderDocument, reauthorize }) {
  administrator(actor);
  const base = `SELECT d.id,d.patient,d.issuer,d.issued,d.validity,d.render,d.version,d.snapshot,d.file_id,
      r.decision,r.at AS reviewed_at,r.reason,r.document_version AS reviewed_version,rv.name AS reviewer_name
    FROM documents d LEFT JOIN sick_leave_reviews r ON r.document=d.id LEFT JOIN users rv ON rv.id=r.reviewer
    WHERE d.type='sickLeaveCertificate'`;
  const item = row => {
    const snapshot = JSON.parse(row.snapshot);
    return {
      id: row.id, patientId: row.patient, patientName: snapshot.patient.name,
      issuerId: row.issuer, issuerName: snapshot.issuer.name, issuedAt: iso(row.issued),
      visitAt: iso(snapshot.visit.at), startDate: snapshot.content.startDate, endDate: snapshot.content.endDate,
      validity: row.validity, pdfReady: row.render === 'ready', version: row.version,
      status: row.decision ?? 'pending', reviewerName: row.reviewer_name ?? null,
      reviewedAt: iso(row.reviewed_at), reason: row.reason ?? null,
    };
  };
  const find = documentId => {
    const row = store.get(`${base} AND d.id=?`, documentId);
    requireThat(row, 404, 'Sick-leave document unavailable.');
    return row;
  };
  if (path === '/api/sick-leave-reviews' && method === 'GET') {
    const view = url.searchParams.get('view') ?? 'pending';
    requireThat(['pending', 'history'].includes(view), 400, 'Choose pending or history.');
    const rows = view === 'pending'
      ? store.all(`${base} AND r.document IS NULL AND d.validity='valid' ORDER BY d.issued,d.id`)
      : store.all(`${base} AND r.document IS NOT NULL ORDER BY r.at DESC,d.id`);
    return rows.map(item);
  }
  const preview = /^\/api\/sick-leave-reviews\/([^/]+)\/pdf$/.exec(path);
  if (preview && method === 'GET') {
    return (async () => {
      const row = find(preview[1]);
      // The existing release rule: only a currently valid document is served.
      requireThat(row.validity === 'valid', 409, 'This document is no longer valid, so it cannot be previewed.');
      let bytes;
      if (row.render === 'ready') bytes = store.readFile(row.file_id);
      else {
        requireThat(typeof renderDocument === 'function', 503, 'The server PDF renderer is not configured.');
        // Rendered from the immutable issued snapshot, not from editable data.
        try { bytes = await renderDocument(JSON.parse(row.snapshot)); }
        catch (error) { throw error instanceof ApiError ? error : new ApiError(502, 'The PDF could not be rendered. Try again.'); }
        requireThat(Buffer.isBuffer(bytes) && bytes.subarray(0, 5).toString() === '%PDF-', 502, 'The renderer did not return a PDF. Try again.');
        administrator(reauthorize());
      }
      store.audit(actor.id, 'sickLeave.reviewPreviewed', row.id);
      return { binary: bytes, mime: 'application/pdf' };
    })();
  }
  const decision = /^\/api\/sick-leave-reviews\/([^/]+)\/decision$/.exec(path);
  if (decision && method === 'POST') {
    fields(body, ['decision', 'reason', 'expectedVersion', 'idempotencyKey']);
    requireThat(['confirm', 'return'].includes(body.decision), 400, 'Choose confirm or return.');
    const returning = body.decision === 'return';
    if (returning) requireThat(typeof body.reason === 'string' && body.reason.trim(), 400, 'Enter a reason for returning the document.');
    const reason = returning ? text(body.reason, 1000) : body.reason == null || body.reason === '' ? null : text(body.reason, 1000);
    return store.transaction(() => store.retry(actor.id, body.idempotencyKey, { path, body }, () => {
      const row = find(decision[1]);
      if (row.decision) {
        const label = row.decision === 'confirmed' ? 'confirmed' : 'returned for correction';
        throw new ApiError(409, `This document was already ${label} by ${row.reviewer_name}. Reload the queue.`);
      }
      requireThat(row.validity === 'valid', 409, 'This document is no longer valid. Reload the queue.');
      requireThat(Number.isInteger(body.expectedVersion) && row.version === body.expectedVersion, 409,
        'This document changed. Reload it and try again.');
      const at = now(), outcome = returning ? 'returned' : 'confirmed';
      store.run('INSERT INTO sick_leave_reviews(document,document_version,decision,reviewer,at,reason) VALUES(?,?,?,?,?,?)',
        row.id, row.version, outcome, actor.id, at, reason);
      store.run('INSERT INTO document_events VALUES(?,?,?,?,?,?)', id(), row.id, actor.id,
        returning ? 'sickLeaveReturned' : 'sickLeaveConfirmed', at, reason ?? 'Confirmed by administrator review.');
      if (returning) {
        // The issuer corrects it through the existing replacement flow.
        const snapshot = JSON.parse(row.snapshot);
        store.run('INSERT INTO notifications(id,recipient,source,message,at) VALUES(?,?,?,?,?)', id(), row.issuer,
          `sickLeaveReturned:${row.id}`,
          `A sick-leave certificate you issued for ${snapshot.patient.name} was returned for correction: ${reason}`, at);
      }
      store.audit(actor.id, returning ? 'sickLeave.returned' : 'sickLeave.confirmed', row.id);
      return item(find(row.id));
    }));
  }
  throw new ApiError(404, 'Endpoint unavailable.');
}

// ---- online payment verification ------------------------------------------

function onlinePayments({ store, now, path, method, url, body, actor, paymentProvider, reauthorize }) {
  const verification = onlineVerification(paymentProvider);
  const select = `SELECT o.*,i.amount_fils AS invoice_fils,i.paid_fils AS invoice_paid,i.status AS invoice_status,
      i.description AS invoice_description,u.name AS patient_name,dv.name AS decided_name
    FROM online_payments o JOIN invoices i ON i.id=o.invoice JOIN users u ON u.id=o.patient
    LEFT JOIN users dv ON dv.id=o.decided_by`;
  const row = o => ({
    id: o.id, invoiceId: o.invoice, invoiceDescription: o.invoice_description, patientId: o.patient,
    patientName: o.patient_name, invoiceAmountFils: o.invoice_fils, invoicePaidFils: o.invoice_paid,
    invoiceStatus: o.invoice_status, amountFils: o.amount_fils, differenceFils: o.invoice_fils - o.amount_fils,
    provider: o.provider, reference: o.reference,
    // The shared workspace stores no uploaded proof; the provider's own
    // settlement record is the evidence a confirmation relies on.
    proof: null, receiptReference: o.payment ?? null, status: o.status,
    submittedAt: iso(o.submitted), lastCheckedAt: iso(o.last_checked), lastOutcome: o.last_outcome ?? null,
    decidedByName: o.decided_name ?? null, decidedAt: iso(o.decided_at), version: o.version,
  });
  const find = submissionId => {
    const found = store.get(`${select} WHERE o.id=?`, submissionId);
    requireThat(found, 404, 'Payment submission unavailable.');
    return found;
  };

  const own = /^\/api\/invoices\/([^/]+)\/online-payments$/.exec(path);
  if (own) {
    const invoice = store.get('SELECT * FROM invoices WHERE id=?', own[1]);
    requireThat(invoice, 404, 'Invoice unavailable.');
    requireThat(actor.role === 'patient' && invoice.patient === actor.id, 403, 'Patient access denied.');
    if (method === 'GET') return store.all(`${select} WHERE o.invoice=? ORDER BY o.submitted DESC`, invoice.id).map(row);
    if (method === 'POST') {
      fields(body, ['amountFils', 'reference', 'idempotencyKey']);
      requireThat(paymentProvider, 503, 'Online payments are not configured on this server. Pay at the front desk.');
      requireThat(Number.isSafeInteger(body.amountFils) && body.amountFils > 0, 400, 'Enter an amount in fils.');
      requireThat(typeof body.reference === 'string' && referencePattern.test(body.reference), 400, 'Enter the payment reference exactly as the provider shows it.');
      return store.transaction(() => store.retry(actor.id, body.idempotencyKey, { path, body }, () => {
        const current = store.get('SELECT * FROM invoices WHERE id=?', invoice.id);
        requireThat(current.status === 'outstanding', 409, 'This invoice is already paid.');
        requireThat(body.amountFils <= current.amount_fils - current.paid_fils, 400, 'The amount is more than what is due.');
        requireThat(!store.get('SELECT 1 FROM online_payments WHERE provider=? AND reference=?', paymentProvider.name, body.reference),
          409, 'This payment reference was already submitted.');
        const submissionId = id();
        store.run('INSERT INTO online_payments(id,invoice,patient,amount_fils,provider,reference,submitted_by,submitted) VALUES(?,?,?,?,?,?,?,?)',
          submissionId, current.id, current.patient, body.amountFils, paymentProvider.name, body.reference, actor.id, now());
        store.audit(actor.id, 'payment.onlineSubmitted', submissionId);
        return row(find(submissionId));
      }));
    }
  }

  administrator(actor);
  if (path === '/api/online-payments' && method === 'GET') {
    const view = url.searchParams.get('view') ?? 'pending';
    requireThat(['pending', 'history'].includes(view), 400, 'Choose pending or history.');
    const query = (url.searchParams.get('query') ?? '').trim().toLowerCase();
    requireThat(query.length <= 100, 400, 'Shorten the search.');
    const like = `%${query.replace(/[\\%_]/g, c => '\\' + c)}%`;
    const rows = store.all(`${select} WHERE ${view === 'pending' ? "o.status='pending'" : "o.status!='pending'"}
      AND (?='' OR lower(u.name) LIKE ? ESCAPE '\\' OR lower(o.invoice) LIKE ? ESCAPE '\\' OR lower(o.reference) LIKE ? ESCAPE '\\')
      ORDER BY ${view === 'pending' ? 'o.submitted,o.id' : 'o.decided_at DESC,o.id'}`, query, like, like, like);
    return { verification, provider: paymentProvider?.name ?? null, rows: rows.map(row) };
  }
  const verify = /^\/api\/online-payments\/([^/]+)\/verify$/.exec(path);
  if (verify && method === 'POST') {
    fields(body, ['expectedVersion', 'idempotencyKey']);
    const key = text(body.idempotencyKey, 128);
    return (async () => {
      const submission = find(verify[1]);
      // Another reviewer (or an earlier attempt) already decided it: report
      // that outcome. Nothing is recorded a second time.
      if (submission.status !== 'pending') return { ...row(submission), alreadyDecided: true };
      requireThat(Number.isInteger(body.expectedVersion) && submission.version === body.expectedVersion, 409,
        'This submission changed. Reload it and try again.');
      requireThat(paymentProvider, 503, 'Online payment verification is not configured on this server. The submission stays in To check.');
      requireThat(submission.provider === paymentProvider.name, 409, 'This submission belongs to a different payment provider.');
      const checked = outcome => store.run('UPDATE online_payments SET last_checked=?,last_outcome=? WHERE id=? AND status=\'pending\'', now(), outcome, submission.id);
      let answer;
      try { answer = await paymentProvider.lookup({ reference: submission.reference }); }
      catch {
        checked('unavailable');
        store.audit(actor.id, 'payment.onlineVerificationUnavailable', submission.id);
        throw new ApiError(503, 'The payment provider did not answer. Nothing was recorded and the submission stays in To check. Try again.');
      }
      administrator(reauthorize());
      return store.transaction(() => {
        const replay = store.get('SELECT * FROM retries WHERE actor=? AND key=?', actor.id, key);
        if (replay) {
          requireThat(replay.fingerprint === 'online-payment-verify:' + submission.id, 409, 'Retry key belongs to different inputs.');
          return JSON.parse(replay.result);
        }
        const current = find(submission.id);
        if (current.status !== 'pending') return { ...row(current), alreadyDecided: true };
        const settled = answer?.status === 'settled' && answer.reference === current.reference && answer.currency === 'BHD' &&
          Number.isSafeInteger(answer.amountFils) && answer.amountFils > 0;
        const finish = result => {
          store.run('INSERT INTO retries VALUES(?,?,?,?)', actor.id, key, 'online-payment-verify:' + current.id, JSON.stringify(result));
          return result;
        };
        if (settled) {
          const invoice = store.get('SELECT * FROM invoices WHERE id=?', current.invoice);
          const due = invoice.amount_fils - invoice.paid_fils;
          let mismatch = null;
          if (answer.amountFils !== current.amount_fils) mismatch = 'amountMismatch';
          else if (invoice.status !== 'outstanding' || answer.amountFils > due) mismatch = 'exceedsBalance';
          if (mismatch) {
            // The provider settled something, but not what the ledger can
            // accept as this invoice's payment. Keep it for a person.
            checked(mismatch); store.audit(actor.id, 'payment.onlineVerificationMismatch', current.id);
            return row(find(current.id));
          }
          const paymentId = id(), at = now(), paid = invoice.paid_fils + answer.amountFils;
          store.run("INSERT INTO payments(id,invoice,amount_fils,method,recorded_by,at,external_reference) VALUES(?,?,?,'online',?,?,?)",
            paymentId, invoice.id, answer.amountFils, actor.id, at, `${current.provider}:${current.reference}`);
          store.run('UPDATE invoices SET paid_fils=?,status=?,version=version+1 WHERE id=?', paid, paid === invoice.amount_fils ? 'paid' : 'outstanding', invoice.id);
          store.run("UPDATE online_payments SET status='confirmed',payment=?,decided_by=?,decided_at=?,last_checked=?,last_outcome='settled',version=version+1 WHERE id=?",
            paymentId, actor.id, at, at, current.id);
          store.audit(actor.id, 'payment.onlineConfirmed', current.id);
          return finish(row(find(current.id)));
        }
        if (answer?.status === 'failed') {
          const at = now();
          store.run("UPDATE online_payments SET status='rejected',decided_by=?,decided_at=?,last_checked=?,last_outcome=?,version=version+1 WHERE id=?",
            actor.id, at, at, 'failed', current.id);
          store.audit(actor.id, 'payment.onlineRejected', current.id);
          return finish(row(find(current.id)));
        }
        checked('inconclusive'); store.audit(actor.id, 'payment.onlineVerificationInconclusive', current.id);
        return row(find(current.id));
      });
    })();
  }
  throw new ApiError(404, 'Endpoint unavailable.');
}

/**
 * A deterministic stand-in for a payment provider, for tests and synthetic
 * demos only (the CLI refuses it for a non-synthetic database). The
 * reference decides the provider's answer:
 *   SIM-OK-<fils>…  settled for <fils>    SIM-FAIL…  failed
 *   SIM-DOWN…       provider unreachable  anything else  still pending
 */
export function simulatedPaymentProvider() {
  return {
    name: 'simulated', simulated: true,
    async lookup({ reference }) {
      const settled = /^SIM-OK-(\d{1,9})(?:-|$)/.exec(reference);
      if (settled) return { status: 'settled', amountFils: Number(settled[1]), currency: 'BHD', reference };
      if (reference.startsWith('SIM-FAIL')) return { status: 'failed', reference };
      if (reference.startsWith('SIM-DOWN')) throw new Error('Simulated provider outage.');
      return { status: 'pending', reference };
    },
  };
}
