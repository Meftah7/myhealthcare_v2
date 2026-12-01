// The chart's Visits and Care team tabs name staff members instead of showing
// their internal account ids.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/data/db/app_database.dart';
import 'package:myhealthcare/domain/identity/identity.dart';
import 'package:myhealthcare/features/patient_chart/presentation/chart_sections.dart';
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
  testWidgets('Visits and Care team show staff names', (tester) async {
    tester.view.physicalSize = const Size(900, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final (c, db) = (await tester.runAsync(seededContainer))!;
    await tester.runAsync(() => signInAs(c, 'staff1@myhealth.demo'));
    // A patient this doctor has seen, who also gets them on the care team.
    final visit = (await tester.runAsync(
      () =>
          (db.select(db.appointments)
                ..where((a) => a.staffId.equals('staff_01'))
                ..limit(1))
              .getSingle(),
    ))!;
    await tester.runAsync(
      () => db
          .into(db.careTeamAssignments)
          .insert(
            CareTeamAssignmentsCompanion.insert(
              id: 'names-test-member',
              patientId: visit.patientId,
              staffId: 'staff_01',
              role: CareTeamRole.values.first,
              assignedAt: DateTime(2026),
            ),
          ),
    );
    final doctor = (await tester.runAsync(
      () => (db.select(
        db.users,
      )..where((u) => u.id.equals('staff_01'))).getSingle(),
    ))!;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(
              children: [
                ChartSectionPicker(visit.patientId),
                ChartSectionContent(visit.patientId),
              ],
            ),
          ),
        ),
      ),
    );
    await _settle(tester);

    for (final tab in ['Visits', 'Care team']) {
      await tester.tap(find.widgetWithText(ChoiceChip, tab));
      await _settle(tester);
      expect(find.textContaining(doctor.fullName), findsWidgets, reason: tab);
      expect(find.textContaining('staff_'), findsNothing, reason: tab);
    }

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
