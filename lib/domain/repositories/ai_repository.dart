library;

import '../../core/result.dart';
import '../entities/entities.dart';

abstract interface class AiSummaryRepository {
  Future<Result<AiSummary?>> cachedFor(String inputHash);

  Future<Result<AiSummary?>> latestForPatient(String patientId);

  Future<Result<void>> save(AiSummary summary);
}
