import 'package:flutter/material.dart';
import 'package:drift/drift.dart' show Value;
import 'package:myhealthcare/domain/enums.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/settings/ui_prefs.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/core/utils/clinic_hours.dart';
import 'package:myhealthcare/data/db/app_database.dart';
import 'package:myhealthcare/data/seed/seeder.dart';
import 'package:myhealthcare/features/admin/presentation/clinic_hours_screen.dart';
import 'package:myhealthcare/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_database.dart';

Future<void> _signInAdmin(ProviderContainer container, AppDatabase db) async {
  await Seeder(db).run();
  await (db.update(db.appointments)..where(
        (a) => a.status.isInValues([
          AppointmentStatus.booked,
          AppointmentStatus.confirmed,
          AppointmentStatus.inProgress,
        ]),
      ))
      .write(
        const AppointmentsCompanion(status: Value(AppointmentStatus.cancelled)),
      );
  final r = await container
      .read(authRepositoryProvider)
      .login(email: 'admin@myhealth.demo', password: Seeder.demoPassword);
  expect(r.isOk, isTrue);
}

void main() {
  group('clinic_hours pure functions', () {
    const weekdaysOnly = ClinicSchedule(openDays: {1, 2, 3, 4, 5});

    test('isClinicDay follows the schedule, not a hardcoded weekend', () {
      final saturday = DateTime(2024, 1, 6);
      final monday = DateTime(2024, 1, 8);
      expect(isClinicDay(saturday, weekdaysOnly), isFalse);
      expect(isClinicDay(monday, weekdaysOnly), isTrue);
    });

    test('nextClinicDay skips closed days', () {
      final friday = DateTime(2024, 1, 5);
      expect(nextClinicDay(friday, weekdaysOnly), DateTime(2024, 1, 8));
    });

    test('isWithinClinicHours respects custom open/close hours', () {
      const schedule = ClinicSchedule(openHour: 9, closeHour: 17);
      expect(
        isWithinClinicHours(DateTime(2024, 1, 1, 8, 30), schedule),
        isFalse,
      );
      expect(isWithinClinicHours(DateTime(2024, 1, 1, 9), schedule), isTrue);
      expect(isWithinClinicHours(DateTime(2024, 1, 1, 17), schedule), isTrue);
      expect(
        isWithinClinicHours(DateTime(2024, 1, 1, 17, 1), schedule),
        isFalse,
      );
    });
  });

  test('ClinicScheduleController defaults to every day, 08:00-20:00', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    final schedule = container.read(clinicScheduleProvider);
    expect(schedule.openDays, {1, 2, 3, 4, 5, 6, 7});
    expect(schedule.openHour, 8);
    expect(schedule.closeHour, 20);
  });

  test('ClinicScheduleController.set persists across a rebuild', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = newTestDatabase();
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(container.dispose);
    await _signInAdmin(container, db);

    await container
        .read(clinicScheduleProvider.notifier)
        .set(
          const ClinicSchedule(
            openDays: {1, 2, 3, 4, 5},
            openHour: 9,
            closeHour: 17,
          ),
        );

    final reread = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(reread.dispose);
    final schedule = reread.read(clinicScheduleProvider);
    expect(schedule.openDays, {1, 2, 3, 4, 5});
    expect(schedule.openHour, 9);
    expect(schedule.closeHour, 17);
  });

  test('the database is the source of truth: another device with an empty '
      'cache picks the schedule up on bootstrap', () async {
    final db = newTestDatabase();
    addTearDown(db.close);

    SharedPreferences.setMockInitialValues({});
    final adminDevice = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(adminDevice.dispose);
    await _signInAdmin(adminDevice, db);
    await adminDevice
        .read(clinicScheduleProvider.notifier)
        .set(
          const ClinicSchedule(
            openDays: {1, 2, 3},
            openHour: 10,
            closeHour: 16,
          ),
        );

    SharedPreferences.setMockInitialValues({});
    final otherDevice = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(otherDevice.dispose);
    expect(otherDevice.read(clinicScheduleProvider).openHour, 8);

    await otherDevice
        .read(clinicScheduleProvider.notifier)
        .hydrateFromDatabase();
    final schedule = otherDevice.read(clinicScheduleProvider);
    expect(schedule.openDays, {1, 2, 3});
    expect(schedule.openHour, 10);
    expect(schedule.closeHour, 16);
  });

  testWidgets('ClinicHoursScreen: turning a day off persists it', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = newTestDatabase();
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: const MaterialApp(
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: ClinicHoursScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final sundayChip = find.widgetWithText(FilterChip, 'Sun');
    expect(sundayChip, findsOneWidget);
    await tester.tap(sundayChip);
    await tester.pumpAndSettle();

    expect(prefs.getStringList('clinic.openDays'), isNot(contains('7')));
  });
}
