import '../../core/result.dart';
import 'document_service.dart';
import 'export_repository.dart';

class DocumentPolicyDraft {
  const DocumentPolicyDraft({
    required this.id,
    required this.document,
    required this.version,
    required this.language,
    required this.disclosure,
    required this.wording,
    required this.clinicalSignatureRequired,
  });
  final String id, language, wording;
  final ExportDocument document;
  final int version;
  final DisclosureProfile disclosure;
  final bool clinicalSignatureRequired;
}

class DocumentPolicy {
  const DocumentPolicy({
    required this.draft,
    this.approvedAt,
    this.approvedByName,
    this.retiredAt,
  });
  final DocumentPolicyDraft draft;
  final DateTime? approvedAt, retiredAt;
  final String? approvedByName;
}

abstract interface class DocumentPolicyRepository {
  Future<Result<List<DocumentPolicy>>> forReview();

  Future<Result<void>> saveDraft(
    DocumentPolicyDraft draft, {
    String? expectedWording,
    bool createOnly = false,
  });

  Future<Result<void>> approve(
    String templateId, {
    required DocumentPolicyDraft expectedDraft,
  });
}
