/// Patients passed between a nurse and a doctor or the front desk.
///
/// A doctor sends a patient to a nurse during a visit.
/// The request is kept inside the nursing intake's note, so no new column is
/// needed: a line that starts with [nurseRequestMarker], with the nurse's own
/// note below it and any earlier notes above it.
library;

/// A nurse's own visit ends by sending the patient to reception, who book
/// the right doctor. Stored as that visit's outcome note.
const nurseReferralMarker = 'Nurse referral to ';

String nurseReferralNote(String department, String message) =>
    '$nurseReferralMarker$department: $message';

({String department, String message})? parseNurseReferral(String? note) {
  if (note == null || !note.startsWith(nurseReferralMarker)) return null;
  final rest = note.substring(nurseReferralMarker.length);
  final colon = rest.indexOf(': ');
  if (colon < 1) return null;
  return (
    department: rest.substring(0, colon),
    message: rest.substring(colon + 2),
  );
}

const nurseRequestMarker = 'Doctor asked: ';

typedef IntakeNote = ({String history, String? request, String note});

/// Splits a stored intake note around its latest doctor's request. A note
/// without one is all nurse's note.
IntakeNote splitIntakeNote(String? raw) {
  final lines = (raw ?? '').split('\n');
  final at = lines.lastIndexWhere((l) => l.startsWith(nurseRequestMarker));
  if (at < 0) return (history: '', request: null, note: raw ?? '');
  return (
    history: lines.sublist(0, at).join('\n'),
    request: lines[at].substring(nurseRequestMarker.length),
    note: lines.sublist(at + 1).join('\n'),
  );
}

/// The stored form of [note] on an intake whose earlier text is [previous].
String composeIntakeNote(String? previous, String note) {
  final parts = splitIntakeNote(previous);
  final request = parts.request;
  if (request == null) return note;
  return [
    if (parts.history.isNotEmpty) parts.history,
    '$nurseRequestMarker$request',
    if (note.isNotEmpty) note,
  ].join('\n');
}
