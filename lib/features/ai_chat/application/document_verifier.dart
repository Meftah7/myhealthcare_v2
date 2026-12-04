/// Only documents MyHealth issued are explained (MyHealth AI document
/// analysis). The app keeps its clinical data on this device, so this device's
/// database is the trusted source:
///
///   • an attached file is accepted only when its exact SHA-256 fingerprint is
///     one MyHealth recorded — the stored file of an issued document, or a PDF
///     this app exported (its fingerprint is written to the audit log when the
///     PDF is built: [recordExportFingerprint]). A logo, letterhead, doctor
///     name or printed code on its own is never proof, and any edit, re-save
///     or scan changes the fingerprint;
///   • the signed-in person must be allowed to read that patient's data (the
///     patient, or a family member with an active grant) — checked now;
///   • an issued version must still be valid (superseded and revoked versions
///     are refused);
///   • the explanation is built from the database record, never from the
///     file's text, so text added to a file can never be explained.
///
/// What leaves the device is [RecordFacts]: the document type, its language
/// and the record's facts — no name, ID, verification code or clinician.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di.dart';
import '../../../data/db/app_database.dart';
import '../../../domain/documents/document_rules.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/enums.dart';
import '../../../domain/repositories/export_repository.dart';
import '../../../services/ai/report_ai_client.dart';
import '../../../services/auth/access_policy.dart';
import '../../auth/application/session.dart';

/// Why a document was or was not accepted.
enum DocumentCheck {
  verified,

  /// No document MyHealth issued has this exact file.
  unknown,

  /// A file the patient uploaded from elsewhere (another hospital, clinic…).
  external,

  /// MyHealth issued it, but not for an account this person may read.
  notAuthorized,

  /// MyHealth issued a newer version.
  superseded,

  /// The clinic withdrew it.
  revoked,
}

/// A verified document: the facts MyHealth AI may explain, and its title.
class VerifiedDocument {
  const VerifiedDocument(this.facts, this.title);
  final RecordFacts facts;
  final String title;
}

typedef DocumentVerification = ({
  DocumentCheck check,
  VerifiedDocument? document,
});

/// The audit action that records an exported PDF's fingerprint.
const exportFingerprintAction = 'document.export.fingerprint';

String documentFingerprint(Uint8List bytes) =>
    crypto.sha256.convert(bytes).toString();

/// Records that this app built [bytes] as [document] for [entityId]: the
/// fingerprint an attached copy is later checked against.
Future<void> recordExportFingerprint(
  AccessPolicy policy, {
  required Uint8List bytes,
  required ExportDocument document,
  required String entityId,
  required String patientId,
  required bool arabic,
}) => policy.audit(
  exportFingerprintAction,
  entityType: document.name,
  entityId: entityId,
  subjectPatientId: patientId,
  detail: jsonEncode({
    'sha256': documentFingerprint(bytes),
    'language': arabic ? 'ar' : 'en',
  }),
);

final documentVerifierProvider = Provider<DocumentVerifier>(
  DocumentVerifier.new,
);

class DocumentVerifier {
  DocumentVerifier(this._ref);
  final Ref _ref;

  AppDatabase get _db => _ref.read(appDatabaseProvider);

  static const DocumentVerification _unknown = (
    check: DocumentCheck.unknown,
    document: null,
  );

  /// Checks an attached file against the documents MyHealth issued here.
  Future<DocumentVerification> verifyFile(Uint8List bytes) async {
    final sha = documentFingerprint(bytes);
    final artifact =
        await (_db.select(_db.documentArtifacts)
              ..where((a) => a.sha256.equals(sha) & a.status.equals('ready'))
              ..limit(1))
            .getSingleOrNull();
    if (artifact != null) return _issued(artifact.issuedVersionId);
    final export =
        await (_db.select(_db.auditLog)
              ..where(
                (a) =>
                    a.action.equals(exportFingerprintAction) &
                    a.detail.like('%"sha256":"$sha"%'),
              )
              ..limit(1))
            .getSingleOrNull();
    if (export != null) return _export(export);
    return _unknown;
  }

  /// A record already in the app (the Explain button in Records): clinic
  /// records are MyHealth's own; files a patient uploaded are not.
  Future<DocumentVerification> verifyRecord(
    MedicalRecord record, {
    required String language,
  }) async {
    if (record.uploadedByPatient) {
      return (check: DocumentCheck.external, document: null);
    }
    if (!await _canRead(record.patientId)) {
      return (check: DocumentCheck.notAuthorized, document: null);
    }
    final facts = recordFacts(
      record,
      language: language,
      family: _family(record.patientId),
    );
    return facts == null
        ? _unknown
        : (
            check: DocumentCheck.verified,
            document: VerifiedDocument(facts, record.title),
          );
  }

  // --- Issued documents ------------------------------------------------------

  Future<DocumentVerification> _issued(String versionId) async {
    final v = await (_db.select(
      _db.issuedDocumentVersions,
    )..where((x) => x.id.equals(versionId))).getSingleOrNull();
    if (v == null) return _unknown;
    final code = await (_db.select(
      _db.documentVerifications,
    )..where((x) => x.issuedVersionId.equals(versionId))).getSingleOrNull();
    switch (code?.validity) {
      case 'superseded':
        return (check: DocumentCheck.superseded, document: null);
      case 'revoked':
        return (check: DocumentCheck.revoked, document: null);
    }
    final finance = v.documentType == ExportDocument.financeStatement.name;
    if (!await _canRead(
      v.patientId,
      scope: finance ? PatientDataScope.financial : PatientDataScope.clinical,
    )) {
      return (check: DocumentCheck.notAuthorized, document: null);
    }
    final content = Map<String, Object?>.from(jsonDecode(v.contentJson) as Map);
    final facts = await _issuedFacts(
      v.documentType,
      v.language == 'ar' ? 'ar' : 'en',
      content,
      family: _family(v.patientId),
    );
    if (facts == null) return _unknown;
    final type = ExportDocument.values.byName(v.documentType);
    return (
      check: DocumentCheck.verified,
      document: VerifiedDocument(
        facts,
        DocumentRules.title(type, arabic: v.language == 'ar'),
      ),
    );
  }

  Future<RecordFacts?> _issuedFacts(
    String type,
    String language,
    Map<String, Object?> c, {
    required bool family,
  }) async {
    final visitDate = _day(c['visitDate']);
    if (visitDate == null) return null;
    RecordFacts facts(Map<String, Object?> content, [String? as]) =>
        RecordFacts(
          type: as ?? type,
          language: language,
          content: {'visitDate': visitDate, ...content},
          family: family,
        );
    switch (type) {
      case 'sickLeaveCertificate':
        final start = _day(c['leaveStart']), end = _day(c['leaveEnd']);
        if (start == null || end == null) return null;
        return facts({
          'leaveStart': start,
          'leaveEnd': end,
          if (c['diagnosis'] case final String d when d.trim().isNotEmpty)
            'diagnosis': d,
        });
      case 'attendanceCertificate':
        return facts({});
      case 'fitnessCertificate':
        return facts({
          'activity': '${c['activity'] ?? ''}',
          'assessment': '${c['assessment'] ?? ''}',
          'restrictions': '${c['restrictions'] ?? ''}',
        });
      case 'completedVisitReport' || 'visitSummary':
        final sections = _sections('${c['sourceText'] ?? ''}');
        return sections.isEmpty ? null : facts({'sections': sections});
      case 'financeStatement':
        final invoice = await (_db.select(
          _db.invoices,
        )..where((i) => i.id.equals('${c['sourceId']}'))).getSingleOrNull();
        if (invoice == null) return null;
        final amount = invoice.totalAmount.toStringAsFixed(3);
        return facts({
          'currency': 'BHD',
          'items': [
            {
              'service': language == 'ar' ? 'الفاتورة' : 'Invoice',
              'amount': amount,
              'status': _label(_name(invoice.status)),
              'date': _day(invoice.issuedAt.toIso8601String()),
            },
          ],
          'total': amount,
          'balance': _name(invoice.status) == 'paid' ? '0.000' : amount,
        });
      default:
        // Referral, prescription, lab and imaging copies come from a record.
        final source = await _ref
            .read(recordRepositoryProvider)
            .byId('${c['sourceId']}');
        final record = source.valueOrNull;
        if (record == null) return null;
        final from = recordFacts(record, language: language, family: family);
        return from == null
            ? null
            : RecordFacts(
                type: type,
                language: language,
                content: {...from.content, 'visitDate': visitDate},
                family: family,
              );
    }
  }

  // --- PDFs this app exported -----------------------------------------------

  Future<DocumentVerification> _export(AuditLogRow row) async {
    final patientId = row.subjectPatientId;
    final entityId = row.entityId;
    if (patientId == null || entityId == null) return _unknown;
    if (!await _canRead(patientId)) {
      return (check: DocumentCheck.notAuthorized, document: null);
    }
    final detail = Map<String, Object?>.from(jsonDecode(row.detail!) as Map);
    final language = detail['language'] == 'ar' ? 'ar' : 'en';
    final family = _family(patientId);
    final type = ExportDocument.values.asNameMap()[row.entityType];
    RecordFacts? facts;
    String title = '';
    switch (type) {
      case ExportDocument.sickLeaveCertificate:
        final s = await (_db.select(
          _db.sickLeaveCertificates,
        )..where((x) => x.id.equals(entityId))).getSingleOrNull();
        if (s == null || s.patientId != patientId) return _unknown;
        facts = RecordFacts(
          type: 'sickLeaveCertificate',
          language: language,
          content: {
            'visitDate': _day(s.issuedAt.toIso8601String()),
            'leaveStart': _day(s.fromDate.toIso8601String()),
            'leaveEnd': _day(s.toDate.toIso8601String()),
            'diagnosis': s.diagnosis,
          },
          family: family,
        );
        title = DocumentRules.title(type!, arabic: language == 'ar');
      case ExportDocument.radiologyReport ||
          ExportDocument.referralLetter ||
          ExportDocument.recordSummary:
        final record =
            (await _ref.read(recordRepositoryProvider).byId(entityId))
                .valueOrNull;
        if (record == null || record.patientId != patientId) return _unknown;
        facts = recordFacts(record, language: language, family: family);
        title = record.title;
      case ExportDocument.visitSummary:
        facts = await _visitFacts(entityId, patientId, language, family);
        title = language == 'ar' ? 'ملخص الزيارة' : 'Visit summary';
      default:
        return _unknown;
    }
    return facts == null
        ? _unknown
        : (
            check: DocumentCheck.verified,
            document: VerifiedDocument(facts, title),
          );
  }

  Future<RecordFacts?> _visitFacts(
    String appointmentId,
    String patientId,
    String language,
    bool family,
  ) async {
    final visit = await (_db.select(
      _db.appointments,
    )..where((a) => a.id.equals(appointmentId))).getSingleOrNull();
    if (visit == null || visit.patientId != patientId) return null;
    final records = await (_db.select(
      _db.medicalRecords,
    )..where((r) => r.appointmentId.equals(appointmentId))).get();
    final medicines = await (_db.select(
      _db.medications,
    )..where((m) => m.appointmentId.equals(appointmentId))).get();
    final ar = language == 'ar';
    final sections = [
      if ((visit.reasonText ?? '').trim().isNotEmpty)
        {'heading': 'Reason for visit', 'text': visit.reasonText!.trim()},
      for (final r in records)
        if ((r.body ?? '').trim().isNotEmpty)
          {'heading': r.title, 'text': r.body!.trim()},
      if (medicines.isNotEmpty)
        {
          'heading': ar ? 'الأدوية' : 'Medicines',
          'text': [
            for (final m in medicines)
              [m.name, ?m.dose, ?m.frequency].join(' · '),
          ].join('\n'),
        },
      if ((visit.outcomeNote ?? '').trim().isNotEmpty)
        {'heading': 'Follow-up', 'text': visit.outcomeNote!.trim()},
    ];
    if (sections.isEmpty) return null;
    return RecordFacts(
      type: 'visitSummary',
      language: language,
      content: {
        'visitDate': _day(visit.slotStart.toIso8601String()),
        'sections': sections,
      },
      family: family,
    );
  }

  // --- Access -----------------------------------------------------------------

  Future<bool> _canRead(
    String patientId, {
    PatientDataScope scope = PatientDataScope.clinical,
  }) => _ref.read(accessPolicyProvider).canRead(patientId, scope: scope);

  /// The document is a family member's (opened through a family grant).
  bool _family(String patientId) {
    final me = _ref.read(currentUserProvider)?.id;
    return me != null && me != patientId;
  }
}

// --- A clinic record as document facts ------------------------------------------

/// The facts of [record] in the shape MyHealth AI explains; null when the
/// record has nothing to explain.
RecordFacts? recordFacts(
  MedicalRecord record, {
  required String language,
  bool family = false,
}) {
  final visitDate = _day(record.occurredAt.toIso8601String());
  final body = (record.body ?? '').trim();
  Map<String, Object?>? content;
  String type;
  switch (record.recordType) {
    case RecordType.labResult:
      type = 'releasedLabReport';
      if (record.labValues.isEmpty) return null;
      content = {
        'panel': record.title,
        'collected': visitDate,
        'tests': [
          for (final v in record.labValues)
            {
              'name': v.analyte,
              'value': _number(v.value),
              'unit': v.unit ?? '',
              'range': v.refLow != null && v.refHigh != null
                  ? '${_number(v.refLow!)}-${_number(v.refHigh!)}'
                  : '',
              'flag': v.abnormalFlag.name,
            },
        ],
        'comment': body,
        'urgent': record.labValues.any(
          (v) => v.abnormalFlag == AbnormalFlag.critical,
        ),
      };
    case RecordType.imaging:
      type = 'releasedImagingReport';
      if (body.isEmpty) return null;
      content = {'study': record.title, 'findings': body};
    case RecordType.referral:
      type = 'referralLetter';
      content = {
        'referredTo': record.sourceFacility ?? '',
        'reason': body,
        'priority': switch (record.referralUrgency) {
          ReferralUrgency.routine => 'Routine',
          ReferralUrgency.urgent => 'Urgent',
          ReferralUrgency.emergency => 'Urgent (emergency)',
          null => '',
        },
      };
    case RecordType.prescription:
      type = 'prescriptionCopy';
      if (body.isEmpty) return null;
      content = {
        'medications': [
          {'name': record.title, 'directions': body},
        ],
      };
    case RecordType.visitNote || RecordType.vaccination || RecordType.discharge:
      type = 'visitSummary';
      if (body.isEmpty) return null;
      content = {
        'sections': [
          {'heading': record.title, 'text': body},
        ],
      };
  }
  return RecordFacts(
    type: type,
    language: language,
    content: {'visitDate': visitDate, ...content},
    family: family,
  );
}

/// "Department: General practice" lines and "Title\ntext" blocks, as the
/// visit report prints them.
List<Map<String, String>> _sections(String sourceText) => [
  for (final block in sourceText.split(RegExp(r'\n\s*\n')))
    if (block.trim().isNotEmpty)
      if (block.trim().split('\n') case final lines
          when lines.length == 1 && lines.first.contains(': '))
        {
          'heading': lines.first.substring(0, lines.first.indexOf(': ')).trim(),
          'text': lines.first.substring(lines.first.indexOf(': ') + 2).trim(),
        }
      else if (block.trim().split('\n') case final lines when lines.length > 1)
        {'heading': lines.first.trim(), 'text': lines.skip(1).join('\n').trim()}
      else
        {'heading': 'Note', 'text': block.trim()},
];

String? _day(Object? iso) {
  if (iso is! String) return null;
  final m = RegExp(r'^\d{4}-\d{2}-\d{2}').firstMatch(iso);
  return m?.group(0);
}

String _number(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

String _name(Object? v) => v is Enum ? v.name : '$v';

String _label(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
