/// Patient document plumbing (P10-01, Phase 5): the identity block every
/// generated PDF carries, plus one-call builders the screens hand to a
/// download button.
///
/// Every builder first asks the export repository to authorize and audit the
/// export — a denial means nothing is built — and produces the document in
/// the app's language (Arabic documents are right-to-left).
library;

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/data/contracts.dart';
import '../../../core/di.dart';
import '../../../core/failures.dart';
import '../../../core/result.dart';
import '../../../domain/clinical/lab_history.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/repositories/export_repository.dart';
import '../../../domain/repositories/record_repository.dart';
import '../../../services/pdf/clinic_pdf.dart';
import '../../../services/pdf/reports.dart';
import '../../ai_chat/application/document_verifier.dart';
import '../../appointments/application/appointment_records_provider.dart';
import '../../patient_chart/application/chart_providers.dart';
import 'patient_data_providers.dart';

bool get _ar => Intl.getCurrentLocale().startsWith('ar');

/// The signed-in patient's identity, shaped for [ClinicPdf].
final pdfIdentityProvider = FutureProvider<PdfIdentity>((ref) async {
  final p = await ref.watch(patientProfileProvider.future);
  // Medications are context, not the document's subject — a failed read
  // must not stop the export.
  final meds = await ref
      .watch(patientMedicationsProvider.future)
      .catchError((Object _) => <Medication>[]);
  return PdfIdentity(
    name: p.fullName,
    patientId: p.id,
    bloodType: p.bloodType,
    dob: p.user.dob,
    allergies: p.allergies,
    conditions: p.chronicConditions,
    medications: [
      for (final m in meds)
        if (m.isActive) [m.name, ?m.dose, ?m.frequency].join(' · '),
    ],
  );
});

/// Resolve the actual document subject through authorized repositories.
final pdfIdentityForPatientProvider =
    FutureProvider.family<PdfIdentity, String>((ref, id) async {
      final result = await ref.watch(patientRepositoryProvider).byId(id);
      final patient = switch (result) {
        Ok(:final value) => value,
        Err(:final failure) => throw failure,
      };
      final medications =
          (await ref.watch(medicationRepositoryProvider).forPatient(id))
              .valueOrNull ??
          <Medication>[];
      return PdfIdentity(
        name: patient.fullName,
        patientId: id,
        dob: patient.user.dob,
        bloodType: patient.bloodType,
        allergies: patient.allergies,
        conditions: patient.chronicConditions,
        medications: [
          for (final m in medications)
            if (m.isCurrent) [m.name, ?m.dose, ?m.frequency].join(' / '),
        ],
      );
    });

/// Registers an issued document and returns its printed verification code.
/// A failure leaves the code off rather than blocking the patient's export.
Future<String?> _verificationCode(
  WidgetRef ref, {
  required ExportDocument document,
  required String entityId,
  required String patientId,
  required String issuer,
  required List<String> summary,
}) async {
  final r = await ref
      .read(documentVerificationRepositoryProvider)
      .issue(
        document: document,
        entityId: entityId,
        patientId: patientId,
        issuer: issuer,
        summary: summary,
      );
  return r.valueOrNull;
}

/// A clinician's licence number, or null when unknown or unreadable.
Future<String?> _licence(WidgetRef ref, String? staffId) async {
  if (staffId == null) return null;
  final r = await ref.read(userRepositoryProvider).staffById(staffId);
  return r.valueOrNull?.licenseNo;
}

Future<Map<String, PreviousLab>> _previousLabs(
  WidgetRef ref,
  MedicalRecord record,
) async {
  if (record.labValues.isEmpty) return const {};
  final repo = ref.read(recordRepositoryProvider);
  final history = <MedicalRecord>[];
  var request = const PageRequest(size: PageLimits.maxSize);
  while (true) {
    final result = await repo.timelinePage(record.patientId, page: request);
    final page = switch (result) {
      Ok(:final value) => value,
      Err(:final failure) => throw failure,
    };
    history.addAll(page.items);
    if (!page.hasMore) break;
    request = request.next;
  }
  return comparableLabHistory(record, history);
}

/// The document identity must match the authorized record subject.
void _samePatient(PdfIdentity identity, String patientId) {
  if (identity.patientId != patientId) {
    throw const AccessDeniedFailure(
      'This document belongs to another patient.',
    );
  }
}

/// Authorize and audit before building anything; throws the denial.
Future<void> _authorize(
  WidgetRef ref,
  String patientId,
  ExportDocument document, {
  String? entityId,
}) async {
  final r = await ref
      .read(exportRepositoryProvider)
      .authorizeExport(
        patientId: patientId,
        document: document,
        entityId: entityId,
      );
  if (r case Err(:final failure)) throw failure;
}

/// Builds the patient's vital-signs report from live data.
Future<Uint8List> buildVitalsReport(WidgetRef ref) async {
  final identity = await ref.read(pdfIdentityProvider.future);
  await _authorize(ref, identity.patientId, ExportDocument.vitalsReport);
  final readings = await ref.read(patientVitalsProvider.future);
  return _checkedPdf(
    ref,
    identity.patientId,
    vitalsReportPdf(patient: identity, readings: readings, arabic: _ar),
  );
}

/// The same vital-signs report for a patient in a staff member's care; the
/// repositories refuse anyone outside that care.
Future<Uint8List> buildVitalsReportFor(WidgetRef ref, String patientId) async {
  await _authorize(ref, patientId, ExportDocument.vitalsReport);
  ref
    ..invalidate(pdfIdentityForPatientProvider(patientId))
    ..invalidate(chartVitalsProvider(patientId));
  final identity = await ref.read(
    pdfIdentityForPatientProvider(patientId).future,
  );
  _samePatient(identity, patientId);
  final readings = await ref.read(chartVitalsProvider(patientId).future);
  return _checkedPdf(
    ref,
    patientId,
    vitalsReportPdf(patient: identity, readings: readings, arabic: _ar),
  );
}

/// Builds a radiology report for one imaging [record].
Future<Uint8List> buildRadiologyReport(
  WidgetRef ref,
  MedicalRecord record,
) async {
  record = await _freshRecord(ref, record);
  final identity = await ref.read(
    pdfIdentityForPatientProvider(record.patientId).future,
  );
  _samePatient(identity, record.patientId);
  await _authorize(
    ref,
    record.patientId,
    ExportDocument.radiologyReport,
    entityId: record.id,
  );
  final doctors = await ref.read(doctorDirectoryProvider.future);
  return _checkedPdf(
    ref,
    record.patientId,
    type: ExportDocument.radiologyReport,
    entityId: record.id,
    radiologyReportPdf(
      patient: identity,
      record: record,
      reportingClinician: doctors[record.authorStaffId]?.name,
      clinicianLicence: await _licence(ref, record.authorStaffId),
      arabic: _ar,
    ),
  );
}

/// Builds a referral letter from an external `referral` record — the one the
/// admin created when referring the patient to another hospital
/// (`sourceFacility` = the hospital, `body` = the reason).
Future<Uint8List> buildReferralLetter(
  WidgetRef ref,
  MedicalRecord record,
) async {
  record = await _freshRecord(ref, record);
  final identity = await ref.read(
    pdfIdentityForPatientProvider(record.patientId).future,
  );
  _samePatient(identity, record.patientId);
  await _authorize(
    ref,
    record.patientId,
    ExportDocument.referralLetter,
    entityId: record.id,
  );
  final doctors = await ref.read(doctorDirectoryProvider.future);
  final clinician = doctors[record.authorStaffId]?.name;
  final issuer = clinician ?? ClinicPdf.clinicName;
  final day = DateFormat('d MMM yyyy');
  final code = await _verificationCode(
    ref,
    document: ExportDocument.referralLetter,
    entityId: record.id,
    patientId: record.patientId,
    issuer: issuer,
    summary: [
      'Referral letter issued ${day.format(record.occurredAt)}',
      'Referred to: ${record.sourceFacility ?? 'External service'}',
      if (record.referralUrgency case final u?) 'Urgency: ${u.name}',
      'Reason: ${(record.body ?? '').trim()}',
    ],
  );
  return _checkedPdf(
    ref,
    record.patientId,
    type: ExportDocument.referralLetter,
    entityId: record.id,
    referralLetterPdf(
      patient: identity,
      destination:
          record.sourceFacility ?? (_ar ? 'جهة خارجية' : 'External service'),
      reason: (record.body ?? '').trim().isEmpty
          ? (_ar ? 'راجع سجل المريض.' : 'See patient record.')
          : record.body!.trim(),
      referringClinic: clinician ?? ClinicPdf.clinicName,
      date: record.occurredAt,
      reference: record.id,
      clinicianLicence: await _licence(ref, record.authorStaffId),
      urgency: record.referralUrgency,
      verificationCode: code,
      arabic: _ar,
    ),
  );
}

/// Builds a sick-leave certificate PDF.
Future<Uint8List> buildSickLeave(
  WidgetRef ref,
  SickLeaveCertificate certificate,
) async {
  // Issued copies are immutable artifacts. Never regenerate one using today's
  // name, locale, template or qualifications.
  final db = ref.read(appDatabaseProvider);
  final official = await (db.select(
    db.issuedDocumentVersions,
  )..where((v) => v.id.equals(certificate.id))).getSingleOrNull();
  if (official != null) {
    if (official.patientId != certificate.patientId) {
      throw const AccessDeniedFailure();
    }
    return switch (await ref
        .read(documentServiceProvider)
        .download(official.id)) {
      Ok(:final value) => value,
      Err(:final failure) => throw failure,
    };
  }
  final current = await ref
      .read(sickLeaveRepositoryProvider)
      .byId(certificate.id);
  certificate = switch (current) {
    Ok(:final value) when value.patientId == certificate.patientId => value,
    Err(:final failure) => throw failure,
    _ => throw const AccessDeniedFailure(),
  };
  final identity = await ref.read(
    pdfIdentityForPatientProvider(certificate.patientId).future,
  );
  _samePatient(identity, certificate.patientId);
  await _authorize(
    ref,
    certificate.patientId,
    ExportDocument.sickLeaveCertificate,
    entityId: certificate.id,
  );
  final doctors = await ref.read(doctorDirectoryProvider.future);
  final clinician =
      doctors[certificate.issuedByStaffId]?.name ??
      (_ar ? 'الطبيب المعالج' : 'Attending clinician');
  final day = DateFormat('d MMM yyyy');
  final code = await _verificationCode(
    ref,
    document: ExportDocument.sickLeaveCertificate,
    entityId: certificate.id,
    patientId: certificate.patientId,
    issuer: clinician,
    summary: [
      'Medical certificate issued ${day.format(certificate.issuedAt)}',
      'Unfit for work or study: ${day.format(certificate.fromDate)} – ${day.format(certificate.toDate)} (${certificate.days} days)',
      'Reason: ${certificate.diagnosis}',
    ],
  );
  return _checkedPdf(
    ref,
    certificate.patientId,
    type: ExportDocument.sickLeaveCertificate,
    entityId: certificate.id,
    sickLeavePdf(
      patient: identity,
      certificate: certificate,
      issuingClinician: clinician,
      clinicianLicence: await _licence(ref, certificate.issuedByStaffId),
      verificationCode: code,
      arabic: _ar,
    ),
  );
}

/// Builds a summary of any stored record — including a patient import, with
/// its issuer, original file fingerprint and review status.
Future<Uint8List> buildRecordSummary(
  WidgetRef ref,
  MedicalRecord record, {
  required String recordTypeLabel,
}) async {
  record = await _freshRecord(ref, record);
  final identity = await ref.read(
    pdfIdentityForPatientProvider(record.patientId).future,
  );
  _samePatient(identity, record.patientId);
  await _authorize(
    ref,
    record.patientId,
    ExportDocument.recordSummary,
    entityId: record.id,
  );
  final doctors = await ref.read(doctorDirectoryProvider.future);
  return _checkedPdf(
    ref,
    record.patientId,
    type: ExportDocument.recordSummary,
    entityId: record.id,
    recordSummaryPdf(
      patient: identity,
      record: record,
      recordTypeLabel: recordTypeLabel,
      authorName: doctors[record.authorStaffId]?.name,
      reviewerName: doctors[record.reviewedByStaffId]?.name,
      previousLabs: await _previousLabs(ref, record),
      arabic: _ar,
    ),
  );
}

/// The original file behind an imported record, exactly as imported.
Future<Uint8List> openOriginalFile(WidgetRef ref, MedicalRecord record) async {
  await _authorize(
    ref,
    record.patientId,
    ExportDocument.originalFile,
    entityId: record.id,
  );
  final r = await ref.read(recordRepositoryProvider).sourceFile(record.id);
  return switch (r) {
    Ok(:final SourceFile value) => value.bytes,
    Err(:final failure) => throw failure,
  };
}

/// Builds a summary of one completed [appointment]: vitals, notes, results
/// and medications linked to it, plus the next booked visit.
Future<Uint8List> buildVisitSummary(
  WidgetRef ref,
  Appointment appointment,
) async {
  final current = await ref
      .read(appointmentRepositoryProvider)
      .byId(appointment.id);
  appointment = switch (current) {
    Ok(:final value) when value.patientId == appointment.patientId => value,
    Err(:final failure) => throw failure,
    _ => throw const AccessDeniedFailure(),
  };
  final identity = await ref.read(
    pdfIdentityForPatientProvider(appointment.patientId).future,
  );
  _samePatient(identity, appointment.patientId);
  await _authorize(
    ref,
    appointment.patientId,
    ExportDocument.visitSummary,
    entityId: appointment.id,
  );
  final bundle = await ref.read(
    appointmentRecordsProvider(appointment.id).future,
  );
  final doctors = await ref.read(doctorDirectoryProvider.future);
  final departments = await ref.read(departmentDirectoryProvider.future);
  final next = await ref
      .read(nextAppointmentProvider.future)
      .catchError((Object _) => null);
  return _checkedPdf(
    ref,
    appointment.patientId,
    type: ExportDocument.visitSummary,
    entityId: appointment.id,
    visitSummaryPdf(
      patient: identity,
      appointment: appointment,
      records: bundle.records,
      vitals: bundle.vitals,
      medications: bundle.medications,
      clinicianName: doctors[appointment.staffId]?.name,
      clinicianLicence: await _licence(ref, appointment.staffId),
      departmentName: departments[appointment.departmentId],
      nextAppointment: next,
      arabic: _ar,
    ),
  );
}

Future<MedicalRecord> _freshRecord(
  WidgetRef ref,
  MedicalRecord intended,
) async {
  final result = await ref.read(recordRepositoryProvider).byId(intended.id);
  return switch (result) {
    Ok(:final value) when value.patientId == intended.patientId => value,
    Err(:final failure) => throw failure,
    _ => throw const AccessDeniedFailure(
      'This document belongs to another patient.',
    ),
  };
}

Future<Uint8List> _checkedPdf(
  WidgetRef ref,
  String patientId,
  Future<Uint8List> document, {
  ExportDocument? type,
  String? entityId,
}) async {
  final bytes = await document;
  final policy = ref.read(accessPolicyProvider);
  await policy.readPatient(patientId, entityType: 'export');
  // The fingerprint MyHealth AI checks an attached copy against: only a file
  // this app built (unchanged) is explained (document_verifier.dart).
  if (type != null && entityId != null) {
    await recordExportFingerprint(
      policy,
      bytes: bytes,
      document: type,
      entityId: entityId,
      patientId: patientId,
      arabic: _ar,
    );
  }
  return bytes;
}
