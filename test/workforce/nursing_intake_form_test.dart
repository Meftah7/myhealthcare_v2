import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/features/patient/presentation/document_download_button.dart';
import 'package:myhealthcare/features/workforce/workforce_home.dart';
import 'package:myhealthcare/features/workforce/workforce_repository.dart';
import 'package:myhealthcare/l10n/app_localizations.dart';

import '../support/sessions.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 80));
  }
}

void main() {
  testWidgets('nurse fills demo vitals, saves them and opens the report', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final (c, db) = (await tester.runAsync(seededContainer))!;
    await tester.runAsync(() => signInAs(c, 'nurse@myhealth.demo'));
    final repo = c.read(workforceRepositoryProvider);
    final intake = (await tester.runAsync(() async {
      final data = await repo.read('intakes');
      return Map<String, dynamic>.from((data['rows'] as List).first as Map);
    }))!;
    // The seeded demo patient has already reached the nurse.
    expect(intake['checked_in_at'], isNotNull);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: NursingIntakeForm(intake: intake)),
        ),
      ),
    );
    await _settle(tester);
    expect(find.byKey(const ValueKey('intake-report')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('intake-demo-values')));
    await tester.pump();
    await tester.ensureVisible(find.text('Save intake'));
    await tester.tap(find.text('Save intake'));
    await _settle(tester);

    final saved = (await tester.runAsync(
      () =>
          (db.select(db.vitals)..where(
                (v) =>
                    v.appointmentId.equals(intake['appointment_id'] as String) &
                    v.recordedByStaffId.equals('staff_nurse'),
              ))
              .get(),
    ))!.single;
    expect(saved.systolic, 122);
    expect(saved.diastolic, 79);
    expect(saved.weightKg, 72.5);
    expect(saved.glucose, 5.4);

    final report = find.byKey(const ValueKey('intake-report'));
    await tester.ensureVisible(report);
    await tester.tap(report);
    await _settle(tester);
    expect(find.byType(DocumentPreviewScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
