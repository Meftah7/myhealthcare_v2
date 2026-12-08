library;

import '../../core/result.dart';

enum ExportDocument {
  vitalsReport,
  radiologyReport,
  referralLetter,
  sickLeaveCertificate,
  recordSummary,
  originalFile,
  visitSummary,
  completedVisitReport,
  attendanceCertificate,
  prescriptionCopy,
  releasedLabReport,
  releasedImagingReport,
  fitnessCertificate,
  financeStatement,
}

abstract interface class ExportRepository {
  Future<Result<void>> authorizeExport({
    required String patientId,
    required ExportDocument document,
    String? entityId,
  });
}
