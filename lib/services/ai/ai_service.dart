library;

import '../../core/failures.dart';
import '../../core/result.dart';
import 'ai_models.dart';

abstract interface class AiService {
  Future<Result<HealthSummary>> summarizeRecords(PatientContext context);
}

class UnavailableAiService implements AiService {
  const UnavailableAiService();

  @override
  Future<Result<HealthSummary>> summarizeRecords(PatientContext context) async {
    return const Err(
      AiFailure('AI is unavailable until a live provider is configured.'),
    );
  }
}
