library;

import '../enums.dart';

abstract final class LabRules {
  static const version = 'demo-lab-rules-v1';

  static const criticalLowFactor = 0.75;
  static const criticalHighFactor = 1.5;

  static AbnormalFlag classify(
    double value, {
    double? refLow,
    double? refHigh,
    double? criticalLow,
    double? criticalHigh,
  }) {
    if (refLow == null && refHigh == null) return AbnormalFlag.unknown;
    if (refLow != null && value < refLow) {
      final limit = criticalLow ?? refLow * criticalLowFactor;
      return value < limit ? AbnormalFlag.critical : AbnormalFlag.low;
    }
    if (refHigh != null && value > refHigh) {
      final limit = criticalHigh ?? refHigh * criticalHighFactor;
      return value > limit ? AbnormalFlag.critical : AbnormalFlag.high;
    }
    return AbnormalFlag.normal;
  }

  static WorkPriority priorityFor(Iterable<AbnormalFlag> flags) {
    if (flags.contains(AbnormalFlag.critical)) return WorkPriority.urgent;
    if (flags.any((f) => f == AbnormalFlag.low || f == AbnormalFlag.high)) {
      return WorkPriority.priority;
    }
    return WorkPriority.routine;
  }

  static Duration reviewWindow(WorkPriority priority) => switch (priority) {
    WorkPriority.urgent => const Duration(hours: 1),
    WorkPriority.priority => const Duration(hours: 24),
    WorkPriority.routine => const Duration(hours: 72),
  };

  static bool needsReview(AbnormalFlag flag) => flag != AbnormalFlag.normal;
}
