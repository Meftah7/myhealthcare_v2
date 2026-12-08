library;

import 'dart:async';
import '../../workspace/workspace_repository.dart';
import '../../workforce/workforce_repository.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/app_sounds.dart';
import '../../../core/data/contracts.dart';
import '../../../core/di.dart';
import '../../../core/failures.dart';
import '../../../core/result.dart';
import '../../../core/utils/format.dart';
import '../../../data/repositories/task_workflow.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/enums.dart';
import '../../../services/rules/risk_detection_service.dart';
import '../../../services/rules/task_generator.dart';
import '../../auth/application/session.dart';

String _staffId(Ref ref) {
  final u = ref.watch(currentUserProvider);
  if (u == null || !u.isStaff) throw StateError('no staff member in session');
  return u.id;
}

final riskDetectionServiceProvider = Provider<RiskDetectionService>(
  (ref) => RiskDetectionService(
    records: ref.watch(recordRepositoryProvider),
    vitals: ref.watch(vitalsRepositoryProvider),
    medications: ref.watch(medicationRepositoryProvider),
    appointments: ref.watch(appointmentRepositoryProvider),
    risk: ref.watch(riskRepositoryProvider),
  ),
);

final taskGeneratorProvider = Provider<TaskGenerator>(
  (ref) => TaskGenerator(
    tasks: ref.watch(taskRepositoryProvider),
    risk: ref.watch(riskRepositoryProvider),
  ),
);

final staffProfileProvider = FutureProvider<Staff>((ref) async {
  final id = _staffId(ref);
  return _unwrap(await ref.watch(userRepositoryProvider).staffById(id));
});

final departmentNameProvider = FutureProvider.family<String?, String?>((
  ref,
  departmentId,
) async {
  if (departmentId == null) return null;
  final all = _unwrap(await ref.watch(departmentRepositoryProvider).all());
  for (final d in all) {
    if (d.id == departmentId) return d.name;
  }
  return null;
});

final staffTodayProvider = FutureProvider<List<Appointment>>((ref) async {
  ref.watch(workspaceChangesProvider);
  final id = _staffId(ref);
  return _unwrap(
    await ref
        .watch(appointmentRepositoryProvider)
        .forStaffInRange(
          id,
          clinicStart(clinicDay()),
          clinicStart(clinicDay().add(const Duration(days: 1))),
        ),
  );
});

final staffQueueProvider = FutureProvider<List<Appointment>>((ref) async {
  final today = await ref.watch(staffTodayProvider.future);
  final open =
      today
          .where(
            (a) =>
                a.status == AppointmentStatus.booked ||
                a.status == AppointmentStatus.confirmed ||
                a.status == AppointmentStatus.checkedIn,
          )
          .toList()
        ..sort((a, b) => a.slotStart.compareTo(b.slotStart));
  return open;
});

final staffDirectoryProvider = FutureProvider<List<Staff>>((ref) async {
  return _unwrap(await ref.watch(userRepositoryProvider).allStaff());
});

String staffNameOf(List<Staff> directory, String id) {
  for (final staff in directory) {
    if (staff.id == id) {
      return staffDisplayName(staff.fullName, staff.jobTitle);
    }
  }
  return id;
}

final patientNameLookupProvider = FutureProvider<Map<String, String>>((
  ref,
) async {
  final patients = await ref.watch(staffPanelProvider.future);
  return {for (final p in patients) p.id: p.fullName};
});

final staffRecordsAuthoredProvider = FutureProvider<List<MedicalRecord>>((
  ref,
) async {
  final id = _staffId(ref);
  return _unwrap(await ref.watch(recordRepositoryProvider).authoredBy(id));
});

final staffPrescriptionsIssuedProvider = FutureProvider<List<Medication>>((
  ref,
) async {
  final id = _staffId(ref);
  return _unwrap(
    await ref.watch(medicationRepositoryProvider).prescribedBy(id),
  );
});

final staffPanelProvider = FutureProvider<List<Patient>>((ref) async {
  _staffId(ref);
  final visible = await ref
      .watch(accessPolicyProvider)
      .clinicallyVisiblePatientIds();
  final repo = ref.watch(patientRepositoryProvider);
  if (visible == null) return _unwrap(await repo.all(limit: 500));
  return [for (final id in visible) _unwrap(await repo.byId(id))];
});

final patientSearchQueryProvider = StateProvider<String>((ref) => '');

final patientSearchPagesProvider = StateProvider<int>((ref) {
  ref.watch(patientSearchQueryProvider);
  return 1;
});

final patientHistoryFilterProvider = StateProvider<String>((ref) => 'all');
final historyRowsPageProvider = FutureProvider<Page<WorkspaceData>>((
  ref,
) async {
  ref.watch(workspaceChangesProvider);
  ref.watch(currentUserProvider);
  final query = ref.watch(patientSearchQueryProvider),
      filter = ref.watch(patientHistoryFilterProvider);
  final pages = ref.watch(patientSearchPagesProvider),
      repo = ref.watch(workspaceRepositoryProvider);
  return loadPages(pages, (request) async {
    final d = await repo.read('history', {
      'query': query,
      'filter': filter,
      'limit': request.size,
      'offset': request.offset,
    });
    final rows = [
      for (final r in d['rows'] as List) Map<String, dynamic>.from(r as Map),
    ];
    final total = d['total'] as int;
    return Page(
      items: rows,
      offset: request.offset,
      hasMore: request.offset + rows.length < total,
      total: total,
    );
  });
});
final patientSearchPageProvider = FutureProvider<Page<Patient>>((ref) async {
  final data = await ref.watch(historyRowsPageProvider.future);
  final repo = ref.watch(patientRepositoryProvider);
  final patients = <Patient>[];
  for (final row in data.items) {
    patients.add(_unwrap(await repo.byId(row['id'] as String)));
  }
  return Page(
    items: patients,
    offset: data.offset,
    hasMore: data.hasMore,
    total: data.total,
  );
});

final patientSearchResultsProvider = FutureProvider<List<Patient>>(
  (ref) async => (await ref.watch(patientSearchPageProvider.future)).items,
);

final patientPickerResultsProvider =
    FutureProvider.family<List<Patient>, String>((ref, query) async {
      return _unwrap(
        await ref
            .watch(patientRepositoryProvider)
            .clinicallyVisible(query: query, limit: 30),
      );
    });

final unacknowledgedFlagsProvider = FutureProvider<List<RiskFlag>>((ref) async {
  return _unwrap(await ref.watch(riskRepositoryProvider).unacknowledged());
});

final departmentWalkInsProvider = FutureProvider<List<WalkInTicket>>((
  ref,
) async {
  final profile = await ref.watch(staffProfileProvider.future);
  final deptId = profile.departmentId;
  if (deptId == null) return const [];
  return _unwrap(
    await ref
        .watch(walkInTicketRepositoryProvider)
        .forDepartment(deptId, openOnly: true),
  );
});

final departmentWalkInsFetchedAtProvider = Provider<DateTime?>((ref) {
  final queue = ref.watch(departmentWalkInsProvider);
  return queue.hasValue && !queue.isLoading ? DateTime.now() : null;
});

final staffTasksProvider = FutureProvider<List<StaffTask>>((ref) async {
  final id = _staffId(ref);
  final tasks = _unwrap(
    await ref.watch(taskRepositoryProvider).forStaff(id, openOnly: true),
  );
  final weight = await ref.watch(aiTaskWeightProvider.future);
  tasks.sort((a, b) => compareStaffTasks(a, b, aiWeight: weight));
  return tasks;
});

final staffAuthorizationProvider = StreamProvider.autoDispose(
  (ref) => ref.watch(accessPolicyProvider).watchAuthorization(),
);

final staffWorkProvider = StreamProvider.autoDispose<List<StaffTask>>((ref) {
  ref.watch(staffAuthorizationProvider);
  final id = _staffId(ref);
  return ref.watch(taskRepositoryProvider).watchForStaff(id);
});

final taskPatientNameProvider = FutureProvider.autoDispose
    .family<String, String>((ref, id) async {
      ref.watch(currentUserProvider);
      return _unwrap(
        await ref.watch(patientRepositoryProvider).byId(id),
      ).fullName;
    });

final aiTaskWeightProvider = FutureProvider<double>((ref) async {
  final r = await ref.watch(settingsRepositoryProvider).get();
  return r.valueOrNull?.aiTaskWeight ?? 0.5;
});

class StaffOps {
  StaffOps(this._ref);
  final Ref _ref;

  Future<int> refreshPanel() async {
    final staffId = _ref.read(currentUserProvider)!.id;
    final patients = await _ref.read(staffPanelProvider.future);
    final detector = _ref.read(riskDetectionServiceProvider);

    try {
      for (final p in patients) {
        _unwrap(await detector.runAndPersist(p));
      }
      final flags = _unwrap(
        await _ref.read(riskRepositoryProvider).unacknowledged(),
      );
      final panelIds = patients.map((p) => p.id).toSet();
      final panelFlags = flags
          .where((f) => panelIds.contains(f.patientId))
          .toList();
      _unwrap(
        await _ref
            .read(taskGeneratorProvider)
            .generateFor(staffId: staffId, flags: panelFlags),
      );
      await _ref.read(taskWorkflowProvider).generate(staffId);
      return panelFlags.length;
    } finally {
      _ref
        ..invalidate(unacknowledgedFlagsProvider)
        ..invalidate(staffTasksProvider);
    }
  }

  Future<void> prioritiseWithAi() async {
    final staffId = _ref.read(currentUserProvider)!.id;
    final tasks = _unwrap(
      await _ref.read(taskRepositoryProvider).forStaff(staffId, openOnly: true),
    );
    final repo = _ref.read(taskRepositoryProvider);
    var completed = 0;
    final owned = tasks.where((t) => t.staffId == staffId).toList();
    try {
      for (final (task, score, rationale) in _rankTasks(owned)) {
        _unwrap(
          await repo.applyAiPriority(
            id: task.id,
            staffId: staffId,
            score: score,
            rationale: rationale,
            expectedVersion: task.version,
          ),
        );
        completed++;
      }
    } on Failure catch (failure) {
      if (completed == 0) rethrow;
      throw PartialOperationFailure(
        completed: completed,
        total: owned.length,
        failure: failure,
      );
    } finally {
      _ref.invalidate(staffTasksProvider);
    }
  }

  Future<void> acknowledgeFlag(String flagId) async {
    final staffId = _ref.read(currentUserProvider)!.id;
    _unwrap(
      await _ref
          .read(riskRepositoryProvider)
          .acknowledge(id: flagId, staffId: staffId),
    );
    _ref
      ..invalidate(unacknowledgedFlagsProvider)
      ..invalidate(staffTasksProvider);
  }

  Future<Result<void>> setTaskStatus(
    String taskId,
    TaskStatus status, {
    int? expectedVersion,
    String? outcome,
    DateTime? reviewAt,
  }) async {
    final staffId = _ref.read(currentUserProvider)!.id;
    final result = await _ref
        .read(taskRepositoryProvider)
        .setStatus(
          id: taskId,
          staffId: staffId,
          status: status,
          expectedVersion: expectedVersion,
          outcome: outcome,
          reviewAt: reviewAt,
        );
    if (result.isOk) _ref.invalidate(staffTasksProvider);
    return result;
  }

  Future<Result<void>> setPresence(PresenceStatus status) async {
    final id = _ref.read(currentUserProvider)!.id;
    final result = await _ref
        .read(userRepositoryProvider)
        .setPresence(id: id, status: status);
    if (result.isOk) {
      unawaited(
        _ref.read(soundPlayerProvider).play(AppSound.forPresence(status)),
      );
      _ref
        ..invalidate(staffProfileProvider)
        ..invalidate(staffDirectoryProvider);
    }
    return result;
  }

  void _refreshQueue() {
    _ref
      ..invalidate(staffTodayProvider)
      ..invalidate(staffQueueProvider)
      ..invalidate(staffMonthProvider);
  }

  Future<void> cancelAppointment(String id, {bool noShow = false}) async {
    final staffId = _ref.read(currentUserProvider)!.id;
    await _ref
        .read(appointmentRepositoryProvider)
        .updateStatus(
          id: id,
          staffId: staffId,
          status: noShow
              ? AppointmentStatus.noShow
              : AppointmentStatus.cancelled,
        );
    _refreshQueue();
  }

  Future<Result<Appointment>> transferAppointment({
    required String id,
    required String toStaffId,
  }) async {
    final actorId = _ref.read(currentUserProvider)!.id;
    final result = await _ref
        .read(appointmentRepositoryProvider)
        .transfer(id: id, fromStaffId: actorId, toStaffId: toStaffId);
    if (result.isOk) {
      await _ref
          .read(auditRepositoryProvider)
          .record(
            action: 'appointment.transfer',
            entityType: 'appointment',
            entityId: id,
            actorUserId: actorId,
          );
      _refreshQueue();
    }
    return result;
  }

  Future<Result<String>> startWalkIn(WalkInTicket ticket) async {
    final me = _ref.read(currentUserProvider)!.id;
    return Result.guardAsync(() async {
      final visit = await _ref.read(appDatabaseProvider).transaction(() async {
        final visit = _unwrap(
          await _ref
              .read(appointmentRepositoryProvider)
              .openWalkInVisit(
                patientId: ticket.patientId,
                staffId: me,
                departmentId: ticket.departmentId,
                ticketTag: ticket.ticketTag,
                reasonText: ticket.reason,
              ),
        );
        _unwrap(
          await _ref
              .read(walkInTicketRepositoryProvider)
              .claim(
                id: ticket.id,
                doctorId: me,
                resultAppointmentId: visit.id,
                expectedVersion: ticket.version,
              ),
        );
        return visit;
      });
      await _ref
          .read(auditRepositoryProvider)
          .record(
            action: 'walkin.start',
            entityType: 'appointment',
            entityId: visit.id,
            actorUserId: me,
            detail: ticket.id,
          );
      _ref.invalidate(departmentWalkInsProvider);
      _refreshQueue();
      return visit.id;
    });
  }
}

final staffOpsProvider = Provider<StaffOps>(StaffOps.new);

enum ScheduleView { year, month, day }

final scheduleViewProvider = StateProvider<ScheduleView>(
  (ref) => ScheduleView.day,
);

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

bool isSameCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

DateTime monthGridStart(DateTime focused) {
  final first = DateTime(focused.year, focused.month);
  return first.subtract(Duration(days: first.weekday - 1));
}

final scheduleFocusedDayProvider = StateProvider<DateTime>(
  (ref) => dayOf(DateTime.now()),
);

final scheduleMonthProvider = Provider<DateTime>((ref) {
  final f = ref.watch(scheduleFocusedDayProvider);
  return DateTime(f.year, f.month);
});

final staffMonthProvider = FutureProvider<List<Appointment>>((ref) async {
  final id = _staffId(ref);
  final start = monthGridStart(ref.watch(scheduleMonthProvider));
  return _unwrap(
    await ref
        .watch(appointmentRepositoryProvider)
        .forStaffInRange(id, start, start.add(const Duration(days: 42))),
  );
});

final staffFocusedDayProvider = Provider<List<Appointment>>((ref) {
  final day = ref.watch(scheduleFocusedDayProvider);
  final all =
      ref.watch(staffMonthProvider).valueOrNull ?? const <Appointment>[];
  return all.where((a) => isSameCalendarDay(a.slotStart, day)).toList()
    ..sort((a, b) => a.slotStart.compareTo(b.slotStart));
});

final scheduleHourHeightProvider = StateProvider<double>((ref) => 132);

const double scheduleHourHeightMin = 72;
const double scheduleHourHeightMax = 220;

final scheduleQueueCurrentIdProvider = StateProvider<String?>((ref) => null);

final scheduleHighlightIdProvider = StateProvider<String?>((ref) => null);

typedef ScheduleCallEntry = ({int count, DateTime at});

class ScheduleCallLog extends Notifier<Map<String, ScheduleCallEntry>> {
  @override
  Map<String, ScheduleCallEntry> build() => const {};

  void bump(String appointmentId) {
    final prior = state[appointmentId]?.count ?? 0;
    state = {...state, appointmentId: (count: prior + 1, at: DateTime.now())};
  }
}

final scheduleCallLogProvider =
    NotifierProvider<ScheduleCallLog, Map<String, ScheduleCallEntry>>(
      ScheduleCallLog.new,
    );

const panelWindowOptions = [7, 30, 90];

final panelWindowProvider = StateProvider<int>((ref) => 90);

class PanelStats {
  const PanelStats({
    required this.total,
    required this.completed,
    required this.noShow,
    required this.cancelled,
    required this.upcoming,
    required this.windowDays,
    this.patientsSeen = 0,
    this.sickLeaves,
    this.prescriptions,
    this.resultsWaiting,
    this.averageWaitMinutes,
  });

  final int total;
  final int completed;
  final int noShow;
  final int cancelled;
  final int upcoming;
  final int windowDays;

  final int patientsSeen;

  final int? sickLeaves;
  final int? prescriptions;

  final int? resultsWaiting;

  final int? averageWaitMinutes;

  double get noShowRate {
    final attended = completed + noShow;
    return attended == 0 ? 0 : noShow / attended;
  }

  double get cancellationRate => total == 0 ? 0 : cancelled / total;

  double get keptPerDay => windowDays == 0 ? 0 : completed / windowDays;
}

final clinicStatsProvider = FutureProvider.autoDispose<PanelStats>((ref) async {
  ref.watch(workspaceChangesProvider);
  const windowDays = 90;
  final now = DateTime.now();
  final from = now.subtract(const Duration(days: windowDays));
  final appts = _unwrap(
    await ref
        .watch(appointmentRepositoryProvider)
        .inRange(from, now.add(const Duration(days: windowDays))),
  );
  var completed = 0, noShow = 0, cancelled = 0, past = 0, upcoming = 0;
  for (final a in appts) {
    switch (a.status) {
      case AppointmentStatus.completed:
        completed++;
        past++;
      case AppointmentStatus.noShow:
        noShow++;
        past++;
      case AppointmentStatus.cancelled:
        if (!a.slotStart.isAfter(now)) cancelled++;
      case AppointmentStatus.inProgress:
        past++;
      case AppointmentStatus.booked ||
          AppointmentStatus.confirmed ||
          AppointmentStatus.checkedIn:
        if (a.slotStart.isAfter(now)) upcoming++;
    }
  }
  return PanelStats(
    total: past + cancelled,
    completed: completed,
    noShow: noShow,
    cancelled: cancelled,
    upcoming: upcoming,
    windowDays: windowDays,
  );
});

bool hasOwnStatistics(StaffRole? role, {required bool shared}) =>
    switch (role) {
      StaffRole.doctor || StaffRole.dentist => true,
      StaffRole.nurse || StaffRole.pharmacist => !shared,
      StaffRole.receptionist || null => false,
    };

final roleStatsProvider = FutureProvider.autoDispose<Map<String, int>>((
  ref,
) async {
  final days = ref.watch(panelWindowProvider);
  ref.watch(currentUserProvider);
  ref.watch(workspaceChangesProvider);
  final data = await ref.watch(workforceRepositoryProvider).read('statistics', {
    'days': days,
  });
  return Map<String, int>.from(data['stats'] as Map);
});

final panelStatsProvider = FutureProvider.autoDispose<PanelStats>((ref) async {
  ref.watch(workspaceChangesProvider);
  final windowDays = ref.watch(panelWindowProvider);
  final me = ref.watch(currentUserProvider)?.id;
  if (me == null) throw const AuthFailure('Staff access is required.');
  final appointments = ref.watch(appointmentRepositoryProvider);
  final sickLeaves = ref.watch(sickLeaveRepositoryProvider);
  final medications = ref.watch(medicationRepositoryProvider);
  final reviews = ref.watch(resultReviewRepositoryProvider);
  final now = DateTime.now();
  final from = now.subtract(Duration(days: windowDays));
  final appts = _unwrap(
    await appointments.forStaffInRange(
      me,
      from,
      now.add(const Duration(days: 90)),
    ),
  );
  var completed = 0, noShow = 0, cancelled = 0, past = 0, upcoming = 0;
  final seen = <String>{};
  final waits = <int>[];
  for (final a in appts) {
    final due = !a.slotStart.isAfter(now);
    switch (a.status) {
      case AppointmentStatus.completed:
        completed++;
        past++;
        seen.add(a.patientId);
        if (a.calledInAt case final called?) {
          waits.add(called.difference(a.slotStart).inMinutes.clamp(0, 240));
        }
      case AppointmentStatus.noShow:
        noShow++;
        past++;
      case AppointmentStatus.cancelled:
        if (due) cancelled++;
      case AppointmentStatus.inProgress:
        past++;
        seen.add(a.patientId);
      case AppointmentStatus.booked ||
          AppointmentStatus.confirmed ||
          AppointmentStatus.checkedIn:
        if (!due) upcoming++;
    }
  }
  final sick = (await sickLeaves.issuedBy(
    me,
  )).valueOrNull?.where((c) => !c.issuedAt.isBefore(from)).length;
  final prescribed = (await medications.prescribedBy(
    me,
    limit: 1000,
  )).valueOrNull?.where((m) => !m.startDate.isBefore(from)).length;
  final waiting = (await reviews.queueFor(me)).valueOrNull?.length;
  return PanelStats(
    total: past + cancelled,
    completed: completed,
    noShow: noShow,
    cancelled: cancelled,
    upcoming: upcoming,
    windowDays: windowDays,
    patientsSeen: seen.length,
    sickLeaves: sick,
    prescriptions: prescribed,
    resultsWaiting: waiting,
    averageWaitMinutes: waits.isEmpty
        ? null
        : (waits.reduce((a, b) => a + b) / waits.length).round(),
  );
});

Iterable<(StaffTask, double, String)> _rankTasks(List<StaffTask> tasks) sync* {
  double base(TaskKind k) => switch (k) {
    TaskKind.unreviewedAbnormalLab => 0.95,
    TaskKind.followUpDue => 0.70,
    TaskKind.medicationReview => 0.60,
    TaskKind.unsignedNote => 0.50,
    TaskKind.referralAction => 0.45,
    TaskKind.other => 0.40,
  };
  for (final t in tasks) {
    var score = base(t.kind);
    final reasons = <String>['${_label(t.kind)} work'];
    if (t.isOverdue) {
      score = (score + 0.10).clamp(0.0, 1.0);
      reasons.add('past its due date');
    }
    if (t.ruleScore >= 0.9) {
      score = (score + 0.05).clamp(0.0, 1.0);
      reasons.add('rule engine marked it urgent');
    }
    yield (t, score, 'Prioritised: ${reasons.join(', ')}.');
  }
}

String _label(TaskKind k) => switch (k) {
  TaskKind.unreviewedAbnormalLab => 'Abnormal-lab review',
  TaskKind.followUpDue => 'Follow-up',
  TaskKind.medicationReview => 'Medication review',
  TaskKind.unsignedNote => 'Unsigned-note',
  TaskKind.referralAction => 'Referral',
  TaskKind.other => 'Clinical',
};

T _unwrap<T>(Result<T> r) => switch (r) {
  Ok(:final value) => value,
  Err(:final failure) => throw failure,
};
