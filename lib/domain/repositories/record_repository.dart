library;

import 'dart:typed_data';

import '../../core/data/contracts.dart';
import '../../core/result.dart';
import '../entities/entities.dart';
import '../enums.dart';

class NewRecord {
  const NewRecord({
    required this.patientId,
    required this.recordType,
    required this.title,
    required this.occurredAt,
    this.authorStaffId,
    this.appointmentId,
    this.body,
    this.sourceFacility,
    this.referralUrgency,
    this.attachmentPath,
    this.extractedText,
    this.labValues = const [],
    this.uploadedByPatient = false,
    this.sourceFile,
    this.idempotencyKey,
    this.allowDuplicate = false,
  });

  final String patientId;
  final RecordType recordType;
  final String title;
  final DateTime occurredAt;
  final String? authorStaffId;
  final String? appointmentId;
  final String? body;
  final String? sourceFacility;
  final ReferralUrgency? referralUrgency;
  final String? attachmentPath;
  final String? extractedText;
  final List<NewLabValue> labValues;
  final bool uploadedByPatient;

  final NewSourceFile? sourceFile;

  final IdempotencyKey? idempotencyKey;

  final bool allowDuplicate;
}

class NewSourceFile {
  const NewSourceFile({
    required this.fileName,
    required this.mimeType,
    required this.bytes,
  });

  final String fileName;
  final String mimeType;
  final Uint8List bytes;

  static const maxBytes = 20 * 1024 * 1024;
}

class SourceFile {
  const SourceFile({required this.document, required this.bytes});
  final SourceDocument document;
  final Uint8List bytes;
}

class NewLabValue {
  const NewLabValue({
    required this.analyte,
    required this.value,
    this.unit,
    this.refLow,
    this.refHigh,
    this.criticalLow,
    this.criticalHigh,
    this.source,
  });

  final String analyte;
  final double value;
  final String? unit;

  final double? refLow;
  final double? refHigh;

  final double? criticalLow;
  final double? criticalHigh;

  final String? source;
}

abstract interface class RecordRepository {
  Future<Result<MedicalRecord>> byId(String id);

  Future<Result<List<MedicalRecord>>> forAppointment(
    String patientId,
    String appointmentId,
  );

  Future<Result<List<MedicalRecord>>> timeline(
    String patientId, {
    int limit = 30,
    int offset = 0,
    Set<RecordType>? types,
    String? textQuery,
  });

  Future<Result<Page<MedicalRecord>>> timelinePage(
    String patientId, {
    PageRequest page = const PageRequest(),
    Set<RecordType>? types,
    String? textQuery,
  });

  Stream<List<MedicalRecord>> watchTimeline(String patientId, {int limit = 30});

  Future<Result<List<MedicalRecord>>> authoredBy(
    String staffId, {
    int limit = 100,
  });

  Future<Result<MedicalRecord>> add(NewRecord record);

  Future<Result<SourceFile>> sourceFile(String recordId);

  Future<Result<MedicalRecord>> reviewImport({
    required String recordId,
    required String staffId,
    required ImportReviewStatus decision,
    String? note,
  });
}

abstract interface class VitalsRepository {
  Future<Result<List<Vitals>>> forPatient(
    String patientId, {
    DateTime? from,
    DateTime? to,
  });

  Stream<List<Vitals>> watchForPatient(String patientId);

  Future<Result<Vitals>> add(Vitals vitals);
}

abstract interface class MedicationRepository {
  Future<Result<List<Medication>>> forPatient(
    String patientId, {
    bool activeOnly = false,
  });

  Future<Result<Medication>> prescribe(Medication medication);

  Future<Result<List<Medication>>> prescribedBy(
    String staffId, {
    int limit = 100,
  });

  Future<Result<void>> discontinue(String id, DateTime endDate);
}
