// "My statistics" counts only the signed-in clinician's own work, and old demo
// bookings get ordinary outcomes instead of all reading as no-shows.

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/db/app_database.dart';
import 'package:myhealthcare/data/seed/seeder.dart';
import 'package:myhealthcare/domain/enums.dart';
import 'package:myhealthcare/features/staff_dashboard/application/staff_providers.dart';
import 'package:myhealthcare/features/staff_dashboard/presentation/panel_analytics_screen.dart';
import 'package:myhealthcare/l10n/app_localizations.dart';

import '../support/sessions.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 80));
  }
}

void main() {
  test('figures cover only the signed-in clinician', () async {
    final (c, db) = await seededContainer();
    await signInAs(c, 'staff1@myhealth.demo');
    final stats = await c.read(panelStatsProvider.future);
    final from = DateTime.now().subtract(const Duration(days: 90));
    final mine =
        (await (db.select(
          db.appointments,
        )..where((a) => a.staffId.equals('staff_01'))).get()).where(
          (a) =>
              a.status == AppointmentStatus.completed &&
              !a.slotStart.isBefore(from),
        );
    expect(stats.completed, mine.length);
    expect(stats.patientsSeen, lessThanOrEqualTo(stats.completed + 1));
    expect(stats.sickLeaves, isNotNull);
    expect(stats.prescriptions, isNotNull);
    expect(stats.resultsWaiting, isNotNull);
  });

  test('old demo bookings are settled, acted-on ones are kept', () async {
    final (_, db) = await seededContainer();
    final later = DateTime(2027, 1, 15);
    final epoch = DateTime(2026, 8, 31);
    Future<List<AppointmentRow>> demo() async =>
        (await db.select(db.appointments).get())
            .where(
              (a) =>
                  a.id.startsWith('appt_patient_') &&
                  a.slotStart.isAfter(epoch),
            )
            .toList();

    final before = await demo();
    final kept = before.firstWhere((a) => a.status == AppointmentStatus.booked);
    await (db.update(
      db.appointments,
    )..where((a) => a.id.equals(kept.id))).write(
      const AppointmentsCompanion(status: Value(AppointmentStatus.noShow)),
    );

    await Seeder(db).settlePastDemoBookings(now: later);
    final after = await demo();
    expect(
      after.where(
        (a) =>
            a.status == AppointmentStatus.booked ||
            a.status == AppointmentStatus.confirmed,
      ),
      isEmpty,
    );
    final noShows = after.where((a) => a.status == AppointmentStatus.noShow);
    expect(noShows.length, lessThan(after.length ~/ 4));
    // Marked absent by a person (no automatic audit entry): left as it was.
    final same = after.firstWhere((a) => a.id == kept.id);
    expect(same.status, AppointmentStatus.noShow);
    expect(same.calledInAt, isNull);

    await Seeder(db).settlePastDemoBookings(now: later);
    expect(
      {for (final a in await demo()) a.id: a.status},
      {for (final a in after) a.id: a.status},
    );
  });

  test('nurse and pharmacist get their own figures', () async {
    final (c, db) = await seededContainer();
    await signInAs(c, 'pharmacy@myhealth.demo');
    final pharmacy = await c.read(roleStatsProvider.future);
    expect(
      pharmacy.keys,
      containsAll(['dispensed', 'patientsServed', 'waiting', 'stockAlerts']),
    );
    await signInAs(c, 'nurse@myhealth.demo');
    c.invalidate(roleStatsProvider);
    final nurse = await c.read(roleStatsProvider.future);
    expect(
      nurse.keys,
      containsAll(['intakesCompleted', 'vitalsRecorded', 'openTasks']),
    );
    await signInAs(c, 'reception@myhealth.demo');
    c.invalidate(roleStatsProvider);
    await expectLater(c.read(roleStatsProvider.future), throwsA(anything));
  });

  test('the administrator still sees the whole clinic', () async {
    final (c, db) = await seededContainer();
    await signInAs(c, 'admin@myhealth.demo');
    final stats = await c.read(clinicStatsProvider.future);
    final from = DateTime.now().subtract(const Duration(days: 90));
    final all = (await db.select(db.appointments).get()).where(
      (a) =>
          a.status == AppointmentStatus.completed &&
          !a.slotStart.isBefore(from),
    );
    expect(stats.completed, all.length);
    expect(stats.completed, greaterThan(0));
  });

  test('nurse, pharmacist and dentist have demo work, added once', () async {
    final (c, db) = await seededContainer();
    final seeder = Seeder(db);
    await seeder.addDemoActivity();
    final visits = (await db.select(db.appointments).get()).length;
    await seeder.addDemoActivity();
    expect((await db.select(db.appointments).get()).length, visits);

    c.read(panelWindowProvider.notifier).state = 90;
    await signInAs(c, 'nurse@myhealth.demo');
    final nurse = await c.read(roleStatsProvider.future);
    for (final key in [
      'intakesCompleted',
      'patientsCaredFor',
      'vitalsRecorded',
      'tasksCompleted',
      'openTasks',
    ]) {
      expect(nurse[key], greaterThan(0), reason: key);
    }
    await signInAs(c, 'pharmacy@myhealth.demo');
    c.invalidate(roleStatsProvider);
    final pharmacy = await c.read(roleStatsProvider.future);
    for (final key in [
      'dispensed',
      'patientsServed',
      'partialOrHeld',
      'questions',
      'stockAlerts',
    ]) {
      expect(pharmacy[key], greaterThan(0), reason: key);
    }
    expect(pharmacy['waiting'], 1, reason: 'the queue is unchanged');
    await signInAs(c, 'dentist@myhealth.demo');
    c.invalidate(panelStatsProvider);
    final dentist = await c.read(panelStatsProvider.future);
    expect(dentist.completed, greaterThan(0));
    expect(dentist.prescriptions, greaterThan(0));
    expect(dentist.averageWaitMinutes, isNotNull);

    // The demo can still be reset afterwards.
    await seeder.reset();
    await seeder.addDemoActivity();
    expect((await db.select(db.medicationDispenses).get()), isNotEmpty);
  });

  test('the figures follow the records', () async {
    final (c, db) = await seededContainer();
    await signInAs(c, 'staff1@myhealth.demo');
    final sub = c.listen(panelStatsProvider, (_, _) {});
    addTearDown(sub.close);
    final before = await c.read(panelStatsProvider.future);
    await (db.update(db.appointments)..where(
          (a) =>
              a.staffId.equals('staff_01') &
              a.status.equalsValue(AppointmentStatus.booked),
        ))
        .write(
          const AppointmentsCompanion(
            status: Value(AppointmentStatus.completed),
          ),
        );
    var after = before.completed;
    for (var i = 0; i < 100 && after == before.completed; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      after = (await c.read(panelStatsProvider.future)).completed;
    }
    expect(after, greaterThan(before.completed));
  });

  test('a visit cannot start before its day', () async {
    final (c, db) = await seededContainer();
    await signInAs(c, 'staff1@myhealth.demo');
    final visit =
        (await (db.select(db.appointments)
                  ..where((a) => a.staffId.equals('staff_01'))
                  ..limit(1))
                .get())
            .single;
    Future<void> moveTo(DateTime start) =>
        (db.update(db.appointments)..where((a) => a.id.equals(visit.id))).write(
          AppointmentsCompanion(
            slotStart: Value(start),
            slotEnd: Value(start.add(const Duration(minutes: 20))),
            status: const Value(AppointmentStatus.booked),
            ticketTag: const Value(null),
          ),
        );
    final appointments = c.read(appointmentRepositoryProvider);
    await moveTo(DateTime.now().add(const Duration(days: 2)));
    final early = await appointments.markArrived(
      visit.id,
      staffId: 'staff_01',
      at: DateTime.now(),
    );
    expect(early.isOk, isFalse);
    await moveTo(DateTime.now());
    final onTheDay = await appointments.markArrived(
      visit.id,
      staffId: 'staff_01',
      at: DateTime.now(),
    );
    expect(onTheDay.isOk, isTrue);
  });

  for (final (email, shown, hidden) in [
    ('pharmacy@myhealth.demo', 'Medicines dispensed', 'Patients seen'),
    ('nurse@myhealth.demo', 'Intakes completed', 'Patients seen'),
    (
      'reception@myhealth.demo',
      'There are no statistics for your role.',
      'Patients seen',
    ),
  ]) {
    testWidgets('the page for $email', (tester) async {
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final (c, _) = (await tester.runAsync(seededContainer))!;
      await tester.runAsync(() => signInAs(c, email));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const PanelAnalyticsScreen(),
          ),
        ),
      );
      await _settle(tester);
      expect(find.text(shown), findsOneWidget);
      expect(find.text(hidden), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('the page shows the new figures and periods', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final (c, _) = (await tester.runAsync(seededContainer))!;
    await tester.runAsync(() => signInAs(c, 'staff1@myhealth.demo'));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const PanelAnalyticsScreen(),
        ),
      ),
    );
    await _settle(tester);
    expect(find.text('My statistics'), findsWidgets);
    for (final label in [
      'Patients seen',
      'Sick leaves',
      'Prescriptions',
      'Results waiting',
      'Average waiting time',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await tester.tap(find.byKey(const ValueKey('stats-window-7')));
    await _settle(tester);
    expect(c.read(panelWindowProvider), 7);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
