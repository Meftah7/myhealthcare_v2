library;

import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums.dart';

part 'ai_usage_entry.freezed.dart';

@freezed
abstract class AiUsageEntry with _$AiUsageEntry {
  const factory AiUsageEntry({
    required String id,
    required AiFeature feature,
    required DateTime at,

    required bool usedLiveModel,

    String? userId,

    String? summary,
  }) = _AiUsageEntry;
}
