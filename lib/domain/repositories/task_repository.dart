library;

import '../../core/result.dart';
import '../entities/entities.dart';
import '../enums.dart';

abstract interface class TaskRepository {
  Future<Result<List<StaffTask>>> forStaff(
    String staffId, {
    bool openOnly = false,
  });

  Stream<List<StaffTask>> watchForStaff(
    String staffId, {
    bool openOnly = false,
  });

  Future<Result<void>> upsert(StaffTask task, {String? sourceId});

  Future<Result<void>> setStatus({
    required String id,
    required String staffId,
    required TaskStatus status,
    int? expectedVersion,
    String? outcome,
    DateTime? reviewAt,
  });

  /// Returns the id of the saved task. [patientId] applies to new tasks only.
  Future<Result<String>> saveOwn({
    required String staffId,
    required String title,
    required WorkPriority priority,
    String? id,
    DateTime? dueAt,
    String note = '',
    int? expectedVersion,
    String? patientId,
  });

  Future<Result<void>> removeOwn({
    required String id,
    required String staffId,
    int? expectedVersion,
  });

  Future<Result<String>> ownNote({required String id, required String staffId});

  Future<Result<void>> applyAiPriority({
    required String id,
    required String staffId,
    required double score,
    required String rationale,
    int? expectedVersion,
  });

  Future<Result<void>> escalate({
    required String id,
    required String staffId,
    required String coverageStaffId,
    required WorkPriority priority,
    int? expectedVersion,
  });
}

abstract interface class RiskRepository {
  Future<Result<List<RiskFlag>>> forPatient(String patientId);

  Future<Result<List<RiskFlag>>> unacknowledged();

  Stream<List<RiskFlag>> watchUnacknowledged();

  Future<Result<void>> upsertByDedupeKey(RiskFlag flag);

  Future<Result<void>> acknowledge({
    required String id,
    required String staffId,
  });
}
