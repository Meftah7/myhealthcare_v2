library;

import '../../core/result.dart';
import 'document_service.dart';
import 'export_repository.dart';

class DocumentVerification {
  const DocumentVerification({
    required this.code,
    required this.documentType,
    required this.patientName,
    required this.issuer,
    required this.summary,
    required this.issuedAt,
    this.issuedVersionId,
    this.validity = DocumentValidity.legacy,
    this.revocationReason,
  });

  final String code;
  final ExportDocument documentType;
  final String patientName;
  final String issuer;

  final List<String> summary;
  final DateTime issuedAt;
  final String? issuedVersionId, revocationReason;
  final DocumentValidity validity;
}

abstract interface class DocumentVerificationRepository {
  Future<Result<String>> bindIssuedVersion(String issuedVersionId);

  Future<Result<void>> revokeIssuedVersion(
    String issuedVersionId, {
    required String reason,
  });

  Future<Result<String>> issue({
    required ExportDocument document,
    required String entityId,
    required String patientId,
    required String issuer,
    required List<String> summary,
  });

  Future<Result<DocumentVerification?>> verify(String code);
}
