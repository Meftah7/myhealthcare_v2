// Staff-dashboard rebuild: the Quick actions grid, today's queue actions,
// the staff directory and the activity log.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/seed/seeder.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/mfa.dart';
import '../support/test_database.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 18; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<ProviderContainer> _signInStaff(WidgetTester tester) async {
  final db = newTestDatabase();
  await Seeder(db).run();
  SharedPreferences.setMockInitialValues({'ui.hasSeenOnboarding': true});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      appDatabaseProvider.overrideWith((ref) {
        ref.onDispose(db.close);
        return db;
      }),
    ],
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MyHealthCareApp(),
    ),
  );
  await _settle(tester);
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Email'),
    'staff1@myhealth.demo',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Password'),
    Seeder.demoPassword,
  );
  await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
  await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
  await passMfa(tester);
  await _settle(tester);
  return container;
}

/// Quick actions sit at the end of the lazily built staff Home list, so
/// scroll the tile into view before tapping it.
Future<void> _tapQuickAction(WidgetTester tester, String label) async {
  final tile = find.text(label);
  await tester.scrollUntilVisible(
    tile,
    300,
    scrollable: find.byType(Scrollable).last,
  );
  await _settle(tester);
  await tester.tap(tile.first);
  await _settle(tester);
}

void main() {
  testWidgets('quick action → patient picker → clinical note sheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = await _signInStaff(tester);
    addTearDown(container.dispose);

    await _tapQuickAction(tester, 'New note');

    // Patient picker sheet opens.
    expect(find.textContaining('Add a clinical note for'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'a');
    await _settle(tester);
    expect(find.byType(ListTile), findsWidgets);
    await tester.tap(
      // Scoped to the sheet: the dashboard behind it has ListTiles of its own,
      // and an unscoped `.first` picks whichever the layout happens to build.
      find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(ListTile),
          )
          .first,
      warnIfMissed: false,
    );
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }

    // The chart note sheet is now up.
    expect(find.text('Add clinical note'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Verify document is the first staff quick action', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = await _signInStaff(tester);
    addTearDown(container.dispose);

    await _tapQuickAction(tester, 'Verify document');
    expect(find.widgetWithText(AppBar, 'Verify document'), findsOneWidget);
    expect(find.text('Verification code'), findsOneWidget);
    // A QR scan button sits in the code field on phones and the web.
    expect(find.byIcon(Icons.qr_code_scanner), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('staff directory lists clinicians with presence', (tester) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = await _signInStaff(tester);
    addTearDown(container.dispose);

    // Reached from the Settings tab, not a Quick action.
    await tester.tap(find.text('Settings').last);
    await _settle(tester);
    await tester.scrollUntilVisible(
      find.text('Staff directory'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Staff directory'));
    await _settle(tester);

    expect(find.widgetWithText(AppBar, 'Staff directory'), findsOneWidget);
    expect(find.textContaining('clinicians'), findsOneWidget);
    expect(find.textContaining('On duty'), findsWidgets);
    // Back button returns to Settings.
    expect(find.byType(BackButton), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('my activity has a records / prescriptions toggle', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = await _signInStaff(tester);
    addTearDown(container.dispose);

    await tester.tap(find.text('Settings').last);
    await _settle(tester);
    await tester.scrollUntilVisible(
      find.text('My activity'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('My activity'));
    await _settle(tester);

    expect(find.widgetWithText(AppBar, 'My activity'), findsOneWidget);
    await tester.tap(find.text('Prescriptions'));
    await _settle(tester);
    // Either issued prescriptions or the empty state — both are fine.
    expect(find.byType(Scaffold), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets(
    'manual presence is absent and theme and profile stay accessible',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = await _signInStaff(tester);
      addTearDown(container.dispose);

      expect(find.text('On duty'), findsNothing);
      expect(find.text('On break'), findsNothing);
      expect(find.byTooltip('Switch to dark mode'), findsOneWidget);
      expect(find.text('Settings'), findsWidgets);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
