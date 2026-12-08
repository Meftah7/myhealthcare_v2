library;

import '../../core/data/contracts.dart';
import '../../core/result.dart';
import '../entities/entities.dart';
import '../enums.dart';

class AuditQuery {
  const AuditQuery({
    this.actorUserId,
    this.entityType,
    this.entityId,
    this.from,
    this.to,
    this.limit = 100,
  });

  final String? actorUserId;
  final String? entityType;
  final String? entityId;
  final DateTime? from;
  final DateTime? to;
  final int limit;
}

abstract interface class AuditRepository {
  Future<Result<void>> record({
    required String action,
    required String entityType,
    String? entityId,
    String? actorUserId,
    String? detail,
  });

  Future<Result<List<AuditEntry>>> query(AuditQuery query);

  Future<Result<Page<AuditEntry>>> queryPage(
    AuditQuery query, {
    PageRequest page = const PageRequest(),
  });
}

abstract interface class SettingsRepository {
  Future<Result<AppSettings>> get();

  Stream<AppSettings> watch();

  Future<Result<void>> update(AppSettings settings);

  Future<Result<({Set<int> openDays, int openHour, int closeHour})?>>
  clinicSchedule();

  Future<Result<void>> setClinicSchedule({
    required Set<int> openDays,
    required int openHour,
    required int closeHour,
  });
}

abstract interface class FeedbackRepository {
  Future<Result<void>> submit({
    required FeedbackCategory category,
    required String message,
    String? reporterId,
  });

  Future<Result<List<UserFeedback>>> all({FeedbackStatus? status});

  Future<Result<void>> setStatus({
    required String id,
    required FeedbackStatus status,
    String? adminId,
  });
}

abstract interface class AiUsageRepository {
  Future<Result<void>> log({
    required AiFeature feature,
    required bool usedLiveModel,
    String? userId,
    String? summary,
  });

  Future<Result<List<AiUsageEntry>>> recent({
    AiFeature? feature,
    int limit = 100,
  });

  Future<Result<Page<AiUsageEntry>>> recentPage({
    AiFeature? feature,
    PageRequest page = const PageRequest(),
  });
}
