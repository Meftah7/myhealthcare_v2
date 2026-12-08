library;

import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums.dart';

part 'medical_record.freezed.dart';

@freezed
abstract class LabValue with _$LabValue {
  const factory LabValue({
    required String id,
    required String recordId,
    required String analyte,
    required double value,
    required AbnormalFlag abnormalFlag,
    String? unit,
    double? refLow,
    double? refHigh,

    String? source,

    String? provenance,
    @Default(VerificationStatus.unverified)
    VerificationStatus verificationStatus,
    String? verifiedByStaffId,
    DateTime? verifiedAt,
  }) = _LabValue;

  const LabValue._();

  bool get isAbnormal =>
      abnormalFlag == AbnormalFlag.low ||
      abnormalFlag == AbnormalFlag.high ||
      abnormalFlag == AbnormalFlag.critical;

  bool get isUnknown => abnormalFlag == AbnormalFlag.unknown;

  bool get needsReview => abnormalFlag != AbnormalFlag.normal;
}

@freezed
abstract class MedicalRecord with _$MedicalRecord {
  const factory MedicalRecord({
    required String id,
    required String patientId,
    required RecordType recordType,
    required String title,
    required DateTime occurredAt,
    required DateTime createdAt,
    @Default([]) List<LabValue> labValues,
    String? authorStaffId,
    String? appointmentId,
    String? body,
    String? sourceFacility,

    ReferralUrgency? referralUrgency,
    String? attachmentPath,
    String? extractedText,

    @Default(false) bool uploadedByPatient,

    String? createdByAccountId,

    @Default(ImportReviewStatus.notRequired) ImportReviewStatus reviewStatus,
    String? reviewedByStaffId,
    DateTime? reviewedAt,
    String? reviewNote,

    SourceDocument? sourceDocument,
  }) = _MedicalRecord;

  const MedicalRecord._();

  bool get hasAttachment => attachmentPath != null || sourceDocument != null;

  bool get awaitingReview => reviewStatus == ImportReviewStatus.pendingReview;
  bool get hasAbnormalLabs => labValues.any((v) => v.isAbnormal);

  bool get hasUnknownLabs => labValues.any((v) => v.isUnknown);
}

@freezed
abstract class SourceDocument with _$SourceDocument {
  const factory SourceDocument({
    required String id,
    required String fileName,
    required String mimeType,
    required int sizeBytes,

    required String sha256,
    required DateTime storedAt,
  }) = _SourceDocument;
}
