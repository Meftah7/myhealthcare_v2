// First-launch experience: the splash intro (which waits for startup and
// offers a slow-start retry), then the three-page intro shown once per device. Skip / Get started
// save completion, continue to sign-in and keep a protected deep link's
// destination; completion survives sign-out.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/app/router.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/seed/seeder.dart';
import 'package:myhealthcare/features/auth/application/session.dart';
import 'package:myhealthcare/features/auth/presentation/splash_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/mfa.dart';
import '../support/test_database.dart';

const _bookTitle = 'Book your visit';
const _recordsTitle = 'Your records in one place';
const _reportsTitle = 'Reports made clearer';

Future<void> _pumpPastSplash(WidgetTester tester) async {
  await tester.pump(kSplashDuration + const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 400));
}

/// The app with an instant bootstrap and no database behind it.
Future<SharedPreferences> _pumpLight(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        appBootstrapProvider.overrideWith((ref) async {}),
      ],
      child: const MyHealthCareApp(),
    ),
  );
  await _pumpPastSplash(tester);
  return sp;
}

/// The full app over a seeded test database, so accounts can sign in.
Future<(ProviderContainer, SharedPreferences)> _pumpSeeded(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
}) async {
  final db = newTestDatabase();
  await Seeder(db).run();
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      appDatabaseProvider.overrideWith((ref) {
        ref.onDispose(db.close);
        return db;
      }),
    ],
  );
  addTearDown(c.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: c, child: const MyHealthCareApp()),
  );
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
  return (c, sp);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<void> _signIn(WidgetTester tester, String email) async {
  await tester.enterText(find.widgetWithText(TextFormField, 'Email'), email);
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Password'),
    Seeder.demoPassword,
  );
  await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
  await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
  await passMfa(tester);
  await _settle(tester);
}

String _location(ProviderContainer c) =>
    c.read(routerProvider).routerDelegate.currentConfiguration.uri.toString();

void main() {
  testWidgets('first launch shows page 1 with progress, Skip and Next', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pumpLight(tester);

    expect(find.text(_bookTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('onboarding-skip')), findsOneWidget);
    expect(find.byKey(const ValueKey('onboarding-next')), findsOneWidget);
    expect(find.bySemanticsLabel('Page 1 of 3'), findsOneWidget);
    expect(find.bySemanticsLabel('Next'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Skip saves completion and continues to sign-in', (tester) async {
    final prefs = await _pumpLight(tester);

    await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(_bookTitle), findsNothing);
    expect(find.text('Sign in'), findsWidgets);
    expect(prefs.getBool('ui.hasSeenOnboarding'), isTrue);
  });

  testWidgets('Next walks the three pages, ending on Get started', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final prefs = await _pumpLight(tester);

    await tester.tap(find.byKey(const ValueKey('onboarding-next')));
    await tester.pumpAndSettle();

    expect(find.text(_recordsTitle), findsOneWidget);
    expect(find.bySemanticsLabel('Page 2 of 3'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding-next')));
    await tester.pumpAndSettle();

    expect(find.text(_reportsTitle), findsOneWidget);
    expect(find.bySemanticsLabel('Page 3 of 3'), findsOneWidget);
    expect(find.byKey(const ValueKey('onboarding-skip')), findsOneWidget);
    expect(find.byKey(const ValueKey('onboarding-next')), findsNothing);
    expect(prefs.getBool('ui.hasSeenOnboarding'), isNull);

    await tester.tap(find.text('Get started'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(_reportsTitle), findsNothing);
    expect(find.text('Sign in'), findsWidgets);
    expect(prefs.getBool('ui.hasSeenOnboarding'), isTrue);
    semantics.dispose();
  });

  testWidgets('swiping also reaches page 2', (tester) async {
    await _pumpLight(tester);
    await tester.fling(find.text(_bookTitle), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text(_recordsTitle), findsOneWidget);
  });

  testWidgets('the splash plays once per launch, not on every sign-in', (
    tester,
  ) async {
    final (c, _) = await _pumpSeeded(
      tester,
      prefs: {'ui.hasSeenOnboarding': true},
    );
    await _pumpPastSplash(tester);
    expect(find.text('Welcome'), findsNothing);

    // Signing in rebuilds the app from its root; the splash stays gone.
    await _signIn(tester, 'patient1@myhealth.demo');
    expect(c.read(sessionProvider).isAuthenticated, isTrue);
    expect(c.read(splashRunProvider).done, isTrue);
    unawaited(c.read(sessionProvider.notifier).logout());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Welcome'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a returning launch goes straight to sign-in', (tester) async {
    await _pumpLight(tester, prefs: {'ui.hasSeenOnboarding': true});

    expect(find.text(_bookTitle), findsNothing);
    expect(find.text('Sign in'), findsWidgets);
  });

  testWidgets('works in Arabic with RTL and localized labels', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpLight(tester, prefs: {'ui.locale': 'ar'});

    expect(
      tester
          .widget<Directionality>(find.byType(Directionality).last)
          .textDirection,
      TextDirection.rtl,
    );
    expect(find.bySemanticsLabel('الصفحة 1 من 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('signing out does not show onboarding again', (tester) async {
    final (c, _) = await _pumpSeeded(
      tester,
      prefs: {'ui.hasSeenOnboarding': true},
    );
    await _signIn(tester, 'patient1@myhealth.demo');
    expect(c.read(sessionProvider).isAuthenticated, isTrue);

    unawaited(c.read(sessionProvider.notifier).logout());
    await _settle(tester);

    expect(find.text(_bookTitle), findsNothing);
    expect(find.text('Sign in'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a protected deep link survives onboarding and sign-in', (
    tester,
  ) async {
    final (c, prefs) = await _pumpSeeded(tester);

    // Signed out: the link is held as the sign-in destination, and no
    // patient data renders beneath the intro.
    c.read(routerProvider).go(AppRoutes.patientVitals);
    await _settle(tester);
    expect(_location(c), startsWith(AppRoutes.login));
    expect(_location(c), contains('from='));
    expect(find.text(_bookTitle), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
    await _settle(tester);
    expect(prefs.getBool('ui.hasSeenOnboarding'), isTrue);
    expect(_location(c), contains('from='));

    await _signIn(tester, 'patient1@myhealth.demo');
    expect(_location(c), AppRoutes.patientVitals);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a deep link opened during start-up survives to sign-in', (
    tester,
  ) async {
    // The MyHealth website opens app destinations such as booking directly;
    // the link arrives while the app is still starting.
    final db = newTestDatabase();
    await Seeder(db).run();
    SharedPreferences.setMockInitialValues({'ui.hasSeenOnboarding': true});
    final sp = await SharedPreferences.getInstance();
    final ready = Completer<void>();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        appDatabaseProvider.overrideWith((ref) {
          ref.onDispose(db.close);
          return db;
        }),
        appBootstrapProvider.overrideWith((ref) => ready.future),
      ],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: const MyHealthCareApp()),
    );
    await _settle(tester);

    c.read(routerProvider).go(AppRoutes.patientBookLanding);
    await _settle(tester);
    expect(_location(c), startsWith('/?from='));

    ready.complete();
    await _pumpPastSplash(tester);
    await _settle(tester);
    expect(_location(c), startsWith(AppRoutes.login));
    expect(
      Uri.parse(_location(c)).queryParameters['from'],
      AppRoutes.patientBookLanding,
    );

    await _signIn(tester, 'patient1@myhealth.demo');
    expect(_location(c), AppRoutes.patientBookLanding);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a stalled startup offers a retry instead of spinning forever', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var attempts = 0;
    final never = Completer<void>();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appBootstrapProvider.overrideWith((ref) async {
            attempts++;
            if (attempts == 1) await never.future;
          }),
        ],
        child: const MyHealthCareApp(),
      ),
    );
    // The intro plays first; the indicator appears once it has to wait.
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.bySemanticsLabel('Loading myhealth'), findsNothing);
    await tester.pump(kSplashDuration);
    await tester.pump();
    expect(find.bySemanticsLabel('Loading myhealth'), findsOneWidget);
    expect(find.text('This is taking longer than usual'), findsNothing);

    await tester.pump(kSplashSlowAfter);
    expect(find.text('This is taking longer than usual'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await _pumpPastSplash(tester);

    expect(attempts, 2);
    expect(find.text('This is taking longer than usual'), findsNothing);
    expect(find.text(_bookTitle), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a failed startup shows the retry screen, not onboarding', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appBootstrapProvider.overrideWith(
            (ref) async => throw Exception('storage unavailable'),
          ),
        ],
        child: const MyHealthCareApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Couldn't load your data"), findsOneWidget);
    expect(find.text(_bookTitle), findsNothing);
  });
}
