library;

import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/ai_summary.dart';

part 'ai_models.freezed.dart';

@freezed
abstract class PatientContext with _$PatientContext {
  const factory PatientContext({
    required String patientId,
    required String contextText,
    required String hash,
    required int approxTokens,
  }) = _PatientContext;
}

@freezed
abstract class HealthSummary with _$HealthSummary {
  const factory HealthSummary({
    required String summaryMarkdown,
    required String modelId,
    required String promptVersion,
    @Default([]) List<KeyEvent> keyEvents,
    @Default([]) List<Trend> trends,
    @Default([]) List<RedFlag> redFlags,
  }) = _HealthSummary;
}
