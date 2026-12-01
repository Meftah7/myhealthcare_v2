// A patient signs in and browses their record (P2-07..P2-16).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/seed/seeder.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/mfa.dart';
import '../support/navigation.dart';
import '../support/test_database.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

void main() {
  testWidgets('patient sees home, timeline and vitals from seeded data', (
    tester,
  ) async {
    // Same width class as the default viewport (medium), but tall enough that
    // Home's Quick actions sit above the fold.
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = newTestDatabase();
    await Seeder(db).run();

    // patient_003 is chronic in the seeded set — plenty of history.
    SharedPreferences.setMockInitialValues({'ui.hasSeenOnboarding': true});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWith((ref) {
            ref.onDispose(db.close);
            return db;
          }),
        ],
        child: const MyHealthCareApp(),
      ),
    );
    await _settle(tester);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'patient3@myhealth.demo',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      Seeder.demoPassword,
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await passMfa(tester);
    await _settle(tester);

    // Home greeting.
    expect(find.textContaining('Good '), findsOneWidget);

    // Records now opens from Home Quick Access.
    await openQuickAccess(tester, 'records');
    expect(find.widgetWithText(AppBar, 'Records'), findsOneWidget);
    final recordsList = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last;
    final position = tester.state<ScrollableState>(recordsList).position;
    position.jumpTo(position.maxScrollExtent);
    await _settle(tester);
    expect(find.text('Your health'), findsNothing);
    expect(find.text('Chat with your doctors'), findsNothing);
    expect(find.text('Chat with doctor'), findsNothing);

    // Vitals and the patient's own health summary open from Records.
    final recordsVitals = find.byKey(const ValueKey('records-vitals'));
    position.jumpTo(0);
    await _settle(tester);
    await tester.ensureVisible(recordsVitals);
    await _settle(tester);
    await tester.tap(recordsVitals);
    await _settle(tester);
    expect(find.widgetWithText(AppBar, 'Vitals'), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
    expect(find.widgetWithText(AppBar, 'Records'), findsOneWidget);

    // The Health summary page is gone: MyHealth AI summarizes reports.
    expect(find.byKey(const ValueKey('records-health-summary')), findsNothing);

    // Vitals opens from Services → Health Tools — a full-screen push, not a
    // bottom tab (patient dashboard rebuild).
    await tester.tap(find.text('Services').first);
    await _settle(tester);
    final vitals = find.byKey(const ValueKey('catalog-vitals'));
    await tester.ensureVisible(vitals);
    await _settle(tester);
    await tester.tap(vitals);
    await _settle(tester);
    expect(find.widgetWithText(AppBar, 'Vitals'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
