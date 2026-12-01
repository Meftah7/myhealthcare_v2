// Accessibility checks (P6-09): contrast, tap-target size, semantic labels,
// and large-text-scale layout, on the key screens.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/db/app_database.dart';
import 'package:myhealthcare/data/seed/seeder.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/mfa.dart';
import '../support/navigation.dart';
import '../support/test_database.dart';

Future<void> _pump(WidgetTester tester) async {
  // Long enough for the opening splash overlay to finish and clear — it holds
  // for kSplashDuration, and until it does it covers the screen the contrast
  // guidelines are measuring.
  for (var i = 0; i < 44; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<Widget> _app(AppDatabase db) async {
  // This suite exercises existing screens, not the onboarding carousel —
  // pre-seed it as already seen so it doesn't sit on top of the login
  // screen and swallow the taps `_login` sends to "Sign in".
  SharedPreferences.setMockInitialValues({'ui.hasSeenOnboarding': true});
  final prefs = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      appDatabaseProvider.overrideWith((ref) {
        ref.onDispose(db.close);
        return db;
      }),
    ],
    child: const MyHealthCareApp(),
  );
}

Future<void> _login(WidgetTester tester, String email) async {
  await tester.enterText(find.widgetWithText(TextFormField, 'Email'), email);
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Password'),
    Seeder.demoPassword,
  );
  final signIn = find.widgetWithText(FilledButton, 'Sign in');
  await tester.ensureVisible(signIn);
  await tester.tap(signIn);
  await passMfa(tester);
  await _pump(tester);
}

void main() {
  testWidgets(
    'login focuses the first invalid field and exposes password state',
    (tester) async {
      final db = newTestDatabase();
      await Seeder(db).run();
      await tester.pumpWidget(await _app(db));
      await _pump(tester);

      final signIn = find.widgetWithText(FilledButton, 'Sign in');
      await tester.ensureVisible(signIn);
      await tester.tap(signIn);
      await tester.pump();
      final email = tester.widget<EditableText>(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'Email'),
          matching: find.byType(EditableText),
        ),
      );
      expect(email.focusNode.hasFocus, isTrue);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'a@b.c',
      );
      await tester.ensureVisible(signIn);
      await tester.tap(signIn);
      await tester.pump();
      final password = tester.widget<EditableText>(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'Password'),
          matching: find.byType(EditableText),
        ),
      );
      expect(password.focusNode.hasFocus, isTrue);

      expect(find.byTooltip('Show password'), findsOneWidget);
      final passwordToggle = find.descendant(
        of: find.widgetWithText(TextFormField, 'Password'),
        matching: find.byType(IconButton),
      );
      tester.widget<IconButton>(passwordToggle).onPressed!();
      await tester.pump();
      expect(find.byTooltip('Hide password'), findsOneWidget);
    },
  );

  testWidgets('login screen meets contrast, tap-target and label guidelines', (
    tester,
  ) async {
    final db = newTestDatabase();
    await Seeder(db).run();
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(await _app(db));
    await _pump(tester);

    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

    handle.dispose();
  });

  testWidgets('patient home meets contrast + tap-target guidelines', (
    tester,
  ) async {
    final db = newTestDatabase();
    await Seeder(db).run();
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(await _app(db));
    await _pump(tester);
    await _login(tester, 'patient1@myhealth.demo');

    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

    handle.dispose();
    // Tear the tree down so the home carousel cancels its auto-advance timer.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('staff dashboard meets contrast + tap-target guidelines', (
    tester,
  ) async {
    final db = newTestDatabase();
    await Seeder(db).run();
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(await _app(db));
    await _pump(tester);
    await _login(tester, 'staff1@myhealth.demo');

    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

    handle.dispose();
    // Tear the tree down so the home carousel cancels its auto-advance timer.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets(
    'admin departments screen meets contrast guidelines in light mode',
    (tester) async {
      // A compact (phone) width — the reported issue is on an iPhone, and the
      // bottom `NavigationBar` (vs. a `NavigationRail` at wider test default
      // sizes) is what actually ships to a phone.
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = newTestDatabase();
      await Seeder(db).run();
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(await _app(db));
      await _pump(tester);
      await _login(tester, 'admin@myhealth.demo');

      // Departments is reached from Settings → Clinic services and schedules.
      await selectCompactDestination(tester, 'Settings');
      await _pump(tester);
      final clinic = find.text('Clinic services and schedules');
      await tester.scrollUntilVisible(
        clinic,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await _pump(tester);
      await tester.tap(clinic.last);
      await _pump(tester);
      await _pump(tester);
      final departments = find.text('Departments');
      await tester.scrollUntilVisible(
        departments,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await _pump(tester);
      await tester.tap(departments.last);
      await _pump(tester);
      await _pump(tester);

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

      handle.dispose();
      // Tear the tree down so any dashboard-driven timer (e.g. the home
      // carousel's auto-advance) cancels instead of tripping the
      // pending-timer assertion.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets('login screen survives a 2x text scale without overflow', (
    tester,
  ) async {
    final db = newTestDatabase();
    await Seeder(db).run();

    await tester.pumpWidget(
      MediaQuery(
        // From the view, then overridden — a bare `MediaQueryData` defaults
        // its size to zero, which made this assertion vacuous: nothing can
        // overflow a window with no width.
        data: MediaQueryData.fromView(
          tester.view,
        ).copyWith(textScaler: const TextScaler.linear(2)),
        child: await _app(db),
      ),
    );
    await _pump(tester);

    expect(tester.takeException(), isNull);
  });
}
