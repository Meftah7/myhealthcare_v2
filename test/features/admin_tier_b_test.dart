// Admin dashboard Tier B: feedback inbox, AI usage log, capacity forecast.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/seed/seeder.dart';
import 'package:myhealthcare/domain/enums.dart';
import 'package:myhealthcare/features/admin/application/admin_providers.dart';
import 'package:myhealthcare/features/admin/application/capacity_forecast.dart';
import 'package:myhealthcare/features/ai_chat/application/care_navigator.dart';
import 'package:myhealthcare/features/auth/application/session.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/mfa.dart';
import '../support/sessions.dart';
import '../support/test_database.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<ProviderContainer> _container() async {
  final db = newTestDatabase();
  await Seeder(db).run();
  SharedPreferences.setMockInitialValues({'ui.hasSeenOnboarding': true});
  final prefs = await SharedPreferences.getInstance();
  return ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      appDatabaseProvider.overrideWithValue(db),
    ],
  );
}

Future<ProviderContainer> _signInAdmin(WidgetTester tester) async {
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
    'admin@myhealth.demo',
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
  });

  test('feedback: submit → admin sees it → resolve', () async {
    final container = await _container();
    addTearDown(container.dispose);
    await container
        .read(sessionProvider.notifier)
        .login(email: 'patient3@myhealth.demo', password: Seeder.demoPassword);
    final me = container.read(currentUserProvider)!.id;

    await container
        .read(feedbackRepositoryProvider)
        .submit(
          category: FeedbackCategory.bug,
          message: 'The medication list does not scroll on my phone.',
          reporterId: me,
        );

    // The inbox is for administrators only.
    await signInAs(container, 'admin@myhealth.demo');
    final open = await container.read(
      feedbackProvider(FeedbackStatus.open).future,
    );
    final mine = open.firstWhere((f) => f.reporterId == me);
    expect(mine.category, FeedbackCategory.bug);
    expect(mine.reporterName, isNotNull);

    await container
        .read(adminActionsProvider)
        .setFeedbackStatus(id: mine.id, status: FeedbackStatus.resolved);

    final stillOpen = await container.read(
      feedbackProvider(FeedbackStatus.open).future,
    );
    expect(stillOpen.any((f) => f.id == mine.id), isFalse);
  });

  test(
    'forecastFromHistory bins by weekday and always returns 7 days',
    () async {
      final container = await _container();
      addTearDown(container.dispose);
      await container
          .read(sessionProvider.notifier)
          .login(email: 'admin@myhealth.demo', password: Seeder.demoPassword);
      final appts = await container.read(allAppointmentsProvider.future);
      final forecast = forecastFromHistory(appts);
      expect(forecast.days, hasLength(7));
      expect(forecast.aiNarrated, isFalse);
      expect(forecast.days.map((d) => d.weekday).toSet(), {
        1,
        2,
        3,
        4,
        5,
        6,
        7,
      });
    },
  );

  test('AI usage is logged when the Care Navigator answers', () async {
    final container = await _container();
    addTearDown(container.dispose);
    await container
        .read(sessionProvider.notifier)
        .login(email: 'patient3@myhealth.demo', password: Seeder.demoPassword);

    await container
        .read(careNavigatorProvider.notifier)
        .send('how do I book an appointment?');

    // The usage log is an operational report — administrators read it.
    await signInAs(container, 'admin@myhealth.demo');
    final log = await container.read(
      aiUsageProvider(AiFeature.careNavigator).future,
    );
    expect(log, isNotEmpty);
    expect(log.first.feature, AiFeature.careNavigator);
    expect(log.first.usedLiveModel, isFalse); // no key in tests
  });

  testWidgets('feedback inbox opens from the dashboard Quick actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 2800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = await _signInAdmin(tester);
    addTearDown(container.dispose);

    // "Feedback" is a Quick-action row tile (the label may carry a count).
    // No `.first` on the scroll target: it throws while nothing matches yet.
    await tester.scrollUntilVisible(
      find.textContaining('Feedback'),
      500,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 40,
    );
    // The open-feedback count loads in after the first scroll and can shift
    // the tile; settle, then bring it fully on screen before tapping.
    await _settle(tester);
    await tester.ensureVisible(find.textContaining('Feedback').first);
    await _settle(tester);
    await tester.tap(find.textContaining('Feedback').first);
    await _settle(tester);
    expect(find.widgetWithText(AppBar, 'Feedback'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Mark resolved'), findsWidgets);

    await tester.tap(
      find.widgetWithText(OutlinedButton, 'Mark resolved').first,
    );
    await _settle(tester);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('historical demand opens from Reports', (tester) async {
    tester.view.physicalSize = const Size(1400, 2800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = await _signInAdmin(tester);
    addTearDown(container.dispose);

    await tester.ensureVisible(find.text('View reports'));
    await _settle(tester);
    await tester.tap(find.text('View reports'));
    await _settle(tester);
    await tester.tap(find.text('Capacity forecast'));
    await _settle(tester);
    expect(find.widgetWithText(AppBar, 'Historical demand'), findsOneWidget);
    expect(find.text('Monday'), findsOneWidget);
    expect(find.text('Sunday'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
