// The nurse screens on a phone: the doctor's "Send to nurse", the nurse's
// "Send to reception" and the desk's "From the nurse" booking.

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/app/router.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/db/app_database.dart';
import 'package:myhealthcare/domain/enums.dart';

import '../support/sessions.dart';

/// Frames plus real time: the database answers on the real event loop.
Future<void> _settle(WidgetTester tester, [int frames = 20]) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await _settle(tester, 3);
  await tester.tap(finder);
  await _settle(tester);
}

void main() {
  testWidgets(
    'doctor sends to a nurse; a nurse visit reaches reception',
    timeout: const Timeout(Duration(minutes: 5)),
    (tester) async {
      late AppDatabase database;
      final (c, patientName) = (await tester.runAsync(() async {
        final (c, db) = await seededContainer(
          prefs: {'ui.hasSeenOnboarding': true},
        );
        database = db;
        await c.read(appBootstrapProvider.future);
        await signInAs(c, 'staff1@myhealth.demo');
        final visits = (await db.select(db.appointments).get())
            .where((a) => a.status == AppointmentStatus.booked)
            .take(2)
            .toList();
        final now = DateTime.now();
        // One open visit for the doctor, one checked-in visit for the nurse.
        for (final (i, v) in visits.indexed) {
          await (db.update(
            db.appointments,
          )..where((a) => a.id.equals(v.id))).write(
            AppointmentsCompanion(
              staffId: Value(i == 0 ? 'staff_01' : 'staff_nurse'),
              slotStart: Value(now),
              slotEnd: Value(now.add(const Duration(minutes: 20))),
              status: Value(
                i == 0
                    ? AppointmentStatus.inProgress
                    : AppointmentStatus.checkedIn,
              ),
              checkedInAt: Value(now),
              // Its ticket number belongs to the day it was booked for.
              ticketTag: const Value(null),
            ),
          );
        }
        await db
            .into(db.nursingIntakes)
            .insert(
              NursingIntakesCompanion.insert(
                id: 'nurse_visit',
                appointmentId: visits[1].id,
                nurseId: 'staff_nurse',
                assignedAt: now,
              ),
            );
        final patient = await (db.select(
          db.users,
        )..where((u) => u.id.equals(visits[1].patientId))).getSingle();
        return (c, patient.fullName);
      }))!;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: c, child: const MyHealthCareApp()),
      );
      await _settle(tester, 40);

      // Doctor, inside the open visit.
      final open = (await tester.runAsync(
        () =>
            (database.select(database.appointments)..where(
                  (a) =>
                      a.staffId.equals('staff_01') &
                      a.status.equalsValue(AppointmentStatus.inProgress),
                ))
                .get(),
      ))!.first;
      c.read(routerProvider).go(AppRoutes.staffConsultation(open.id));
      await _settle(tester, 40);
      await _tap(
        tester,
        find.byKey(const ValueKey('consultation-send-to-nurse')),
      );
      await _tap(tester, find.byKey(const ValueKey('send-nurse-picker')));
      await _tap(tester, find.text('Maryam Hasan').last);
      await tester.enterText(
        find.byKey(const ValueKey('send-nurse-request')),
        'Check blood pressure',
      );
      await _settle(tester, 4);
      await _tap(tester, find.byKey(const ValueKey('send-nurse-confirm')));
      expect(find.textContaining('With the nurse'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('nurse-request-cancel')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // Nurse: the doctor's patient is first; the nurse visit goes on.
      await tester.runAsync(() => signInAs(c, 'nurse@myhealth.demo'));
      await _settle(tester, 10);
      c.read(routerProvider).go(AppRoutes.staffDashboard);
      await _settle(tester, 40);
      expect(find.text('Sent by doctor'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text(patientName),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, find.text(patientName).last);
      await tester.enterText(
        find.byKey(const ValueKey('intake-temperature')),
        '37.9',
      );
      // The field scrolls itself into view; let that finish first.
      await _settle(tester, 10);
      await _tap(tester, find.byKey(const ValueKey('intake-clinic')));
      await _tap(tester, find.text('Family Medicine').last);
      await tester.ensureVisible(
        find.byKey(const ValueKey('intake-reception-message')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('intake-reception-message')),
        'Fever for two days',
      );
      await _settle(tester, 4);
      await _tap(tester, find.text('Send to reception'));
      expect(find.text('Done'), findsOneWidget);
      await _tap(tester, find.text('Done'));
      expect(tester.takeException(), isNull);

      // Reception: the patient waits under "From the nurse".
      await tester.runAsync(() => signInAs(c, 'reception@myhealth.demo'));
      await _settle(tester, 10);
      c.read(routerProvider).go(AppRoutes.staffDashboard);
      await _settle(tester, 40);
      await tester.scrollUntilVisible(
        find.text('From the nurse'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, find.textContaining('Fever for two days').first);
      await _settle(tester, 20);
      expect(find.text('Book for $patientName'), findsOneWidget);
      expect(find.text('From the nurse: Fever for two days'), findsOneWidget);
      expect(find.text('Family Medicine'), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      c.dispose();
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
