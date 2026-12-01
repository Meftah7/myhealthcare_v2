// Shift handover shows people's names, not their codes.

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/app/router.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/db/app_database.dart';
import 'package:myhealthcare/data/repositories/task_workflow.dart';
import 'package:myhealthcare/domain/enums.dart';
import 'package:myhealthcare/features/auth/application/session.dart';

import '../support/sessions.dart';

/// Frames plus real time: the database answers on the real event loop.
Future<void> _settle(WidgetTester tester, [int frames = 40]) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets(
    'handover names the patient and who is offering work',
    timeout: const Timeout(Duration(minutes: 5)),
    (tester) async {
      late String patientName;
      late String senderName;
      final c = (await tester.runAsync(() async {
        final (c, db) = await seededContainer(
          prefs: {'ui.hasSeenOnboarding': true},
        );
        await signInAs(c, 'staff1@myhealth.demo');
        final patient = (await c.read(patientRepositoryProvider).search(''))
            .valueOrNull!
            .first;
        final readable =
            (await c.read(patientRepositoryProvider).byId(patient.id))
                .valueOrNull!;
        patientName = readable.fullName;
        await db
            .into(db.staffTasks)
            .insert(
              StaffTasksCompanion.insert(
                id: 'handover-name',
                staffId: 'staff_01',
                patientId: Value(patient.id),
                title: 'Call about the result',
                kind: TaskKind.other,
                status: const Value(TaskStatus.open),
                createdAt: Value(DateTime.now()),
              ),
            );
        // A colleague offers this doctor one of their own tasks.
        await signInAs(c, 'staff2@myhealth.demo');
        senderName = c.read(currentUserProvider)!.fullName;
        await db
            .into(db.staffTasks)
            .insert(
              StaffTasksCompanion.insert(
                id: 'handover-offer',
                staffId: 'staff_02',
                title: 'Check the supplies',
                kind: TaskKind.other,
                status: const Value(TaskStatus.open),
                createdAt: Value(DateTime.now()),
              ),
            );
        await c
            .read(taskWorkflowProvider)
            .offer(
              actor: 'staff_02',
              tasks: {'handover-offer': 1},
              recipient: 'staff_01',
              reason: 'End of shift',
              expires: DateTime.now().add(const Duration(hours: 4)),
            );
        await signInAs(c, 'staff1@myhealth.demo');
        return c;
      }))!;
      tester.view.physicalSize = const Size(390, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: c, child: const MyHealthCareApp()),
      );
      await _settle(tester);
      c.read(routerProvider).go('${AppRoutes.staffTasks}/handover');
      await _settle(tester);

      // The offer says how many tasks, and from whom.
      expect(find.textContaining('1 task from '), findsOneWidget);
      expect(find.textContaining(senderName), findsWidgets);

      await tester.scrollUntilVisible(
        find.text('Call about the result'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await _settle(tester, 10);
      expect(find.textContaining(patientName), findsWidgets);
      expect(find.textContaining('patient_0'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      c.dispose();
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
