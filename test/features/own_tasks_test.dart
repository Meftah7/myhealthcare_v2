import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/db/app_database.dart';
import 'package:myhealthcare/data/repositories/task_workflow.dart';
import 'package:myhealthcare/domain/entities/staff_task.dart';
import 'package:myhealthcare/domain/enums.dart';
import 'package:myhealthcare/features/auth/application/session.dart';
import 'package:myhealthcare/features/staff_dashboard/application/staff_providers.dart';

import '../support/sessions.dart';

void main() {
  for (final email in [
    'staff1@myhealth.demo',
    'nurse@myhealth.demo',
    'reception@myhealth.demo',
    'pharmacy@myhealth.demo',
    'dentist@myhealth.demo',
  ]) {
    test('$email adds, edits and removes an own task', () async {
      final (c, db) = await seededContainer();
      await c.read(appBootstrapProvider.future);
      await signInAs(c, email);
      final me = c.read(currentUserProvider)!.id;
      final repo = c.read(taskRepositoryProvider);
      Future<List<StaffTask>> own() async => [
        for (final t in (await repo.forStaff(me)).valueOrNull!)
          if (t.isOwn) t,
      ];

      final added = await repo.saveOwn(
        staffId: me,
        title: ' Call the supplier ',
        priority: WorkPriority.routine,
        note: 'Before noon',
      );
      expect(added.failureOrNull, isNull);
      var task = (await own()).single;
      expect(task.title, 'Call the supplier');

      final due = DateTime(2027, 1, 2, 9, 30);
      final edited = await repo.saveOwn(
        id: task.id,
        staffId: me,
        title: 'Order gloves',
        priority: WorkPriority.urgent,
        dueAt: due,
        note: 'Two boxes',
        expectedVersion: task.version,
      );
      expect(edited.failureOrNull, isNull);
      final stale = await repo.saveOwn(
        id: task.id,
        staffId: me,
        title: 'Old',
        priority: WorkPriority.routine,
        expectedVersion: task.version,
      );
      expect(stale.isOk, isFalse);
      task = (await own()).single;
      expect(task.title, 'Order gloves');
      expect(task.priority, WorkPriority.urgent);
      expect(task.dueAt, due);
      expect(
        (await repo.ownNote(id: task.id, staffId: me)).valueOrNull,
        'Two boxes',
      );

      final removed = await repo.removeOwn(
        id: task.id,
        staffId: me,
        expectedVersion: task.version,
      );
      expect(removed.failureOrNull, isNull);
      expect(await own(), isEmpty);
      final row = await (db.select(
        db.staffTasks,
      )..where((t) => t.id.equals(task.id))).getSingle();
      expect(row.status, TaskStatus.dismissed);
    });
  }

  test('a new task can name a patient and be sent to a nurse', () async {
    final (c, db) = await seededContainer();
    await c.read(appBootstrapProvider.future);
    await signInAs(c, 'staff1@myhealth.demo');
    final me = c.read(currentUserProvider)!.id;
    final patient = (await c.read(staffPanelProvider.future)).first.id;
    final saved = await c
        .read(taskRepositoryProvider)
        .saveOwn(
          staffId: me,
          patientId: patient,
          title: 'Check blood pressure',
          priority: WorkPriority.routine,
        );
    expect(saved.failureOrNull, isNull);
    final workflow = c.read(taskWorkflowProvider);
    expect(await workflow.canReassign([patient]), isFalse);
    await workflow.offer(
      actor: me,
      tasks: {
        saved.valueOrNull!: (await workflow.context(
          saved.valueOrNull!,
          me,
        )).task.version,
      },
      recipient: 'staff_nurse',
      reason: 'Please check',
      expires: DateTime.now().add(const Duration(hours: 24)),
    );
    await signInAs(c, 'nurse@myhealth.demo');
    final offer = (await workflow.pending('staff_nurse')).single;
    await workflow.decide('staff_nurse', offer.bundle, accept: true);
    final row = await (db.select(
      db.staffTasks,
    )..where((t) => t.id.equals(saved.valueOrNull!))).getSingle();
    expect(row.patientId, patient);
    expect(row.coverageStaffId, 'staff_nurse');
  });

  test('system work and other people\'s tasks cannot be changed', () async {
    final (c, db) = await seededContainer();
    await db
        .into(db.staffTasks)
        .insert(
          StaffTasksCompanion.insert(
            id: 'system-work',
            staffId: 'staff_01',
            title: 'Review result',
            kind: TaskKind.unreviewedAbnormalLab,
          ),
        );
    await signInAs(c, 'staff1@myhealth.demo');
    final repo = c.read(taskRepositoryProvider);
    expect(
      (await repo.removeOwn(id: 'system-work', staffId: 'staff_01')).isOk,
      isFalse,
    );
    expect(
      (await repo.saveOwn(
        id: 'system-work',
        staffId: 'staff_01',
        title: 'Changed',
        priority: WorkPriority.routine,
      )).isOk,
      isFalse,
    );
    await repo.saveOwn(
      staffId: 'staff_01',
      title: 'Mine',
      priority: WorkPriority.routine,
    );
    final mine = (await repo.forStaff(
      'staff_01',
    )).valueOrNull!.firstWhere((t) => t.isOwn);

    await c.read(appBootstrapProvider.future);
    await signInAs(c, 'nurse@myhealth.demo');
    expect(
      (await repo.removeOwn(id: mine.id, staffId: 'staff_nurse')).isOk,
      isFalse,
    );
    expect(
      (await c
              .read(taskRepositoryProvider)
              .removeOwn(id: mine.id, staffId: 'staff_01'))
          .isOk,
      isFalse,
    );
  });
}
