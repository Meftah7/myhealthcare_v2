/// Staff task + risk flag contracts (P1-11).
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

  /// Insert missing work, or refresh title/kind/rule score on existing work.
  /// Status, deadline, ownership, cover and AI fields are preserved on conflict.
  /// Source urgency may increase priority but cannot lower it.
  Future<Result<void>> upsert(StaffTask task, {String? sourceId});

  Future<Result<void>> setStatus({
    required String id,
    required String staffId,
    required TaskStatus status,
    int? expectedVersion,
    String? outcome,
    DateTime? reviewAt,
  });

  /// Adds the staff member's own to-do, or edits it when [id] is given.
  /// The note is kept in the task's history.
  Future<Result<void>> saveOwn({
    required String staffId,
    required String title,
    required WorkPriority priority,
    String? id,
    DateTime? dueAt,
    String note = '',
    int? expectedVersion,
  });

  /// Takes the staff member's own to-do off their lists. History is kept.
  Future<Result<void>> removeOwn({
    required String id,
    required String staffId,
    int? expectedVersion,
  });

  /// The latest note on an own to-do; empty when there is none.
  Future<Result<String>> ownNote({required String id, required String staffId});

  /// Writes AI priority + rationale onto an existing task (P5-10).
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

  /// Insert or refresh a flag, keyed by [RiskFlag.dedupeKey] so the same
  /// finding isn't recorded twice (P5-02).
  Future<Result<void>> upsertByDedupeKey(RiskFlag flag);

  Future<Result<void>> acknowledge({
    required String id,
    required String staffId,
  });
}
