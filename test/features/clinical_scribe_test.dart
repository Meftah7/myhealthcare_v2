// Tier B: the AI Clinical Scribe (offline structuring + save) and the staff
// patient summary provider.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/core/app_environment.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/core/result.dart';
import 'package:myhealthcare/data/seed/seeder.dart';
import 'package:myhealthcare/features/ai_scribe/application/clinical_scribe.dart';
import 'package:myhealthcare/features/auth/application/session.dart';
import 'package:myhealthcare/features/patient_chart/application/chart_summary_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/mfa.dart';
import '../support/test_database.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<ProviderContainer> _container({AppMode mode = AppMode.demo}) async {
  final db = newTestDatabase();
  await Seeder(db).run();
  SharedPreferences.setMockInitialValues({'ui.hasSeenOnboarding': true});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      appModeProvider.overrideWithValue(mode),
      appDatabaseProvider.overrideWith((ref) {
        ref.onDispose(db.close);
        return db;
      }),
    ],
  );
  await container
      .read(sessionProvider.notifier)
      .login(email: 'staff1@myhealth.demo', password: Seeder.demoPassword);
  return container;
}

/// Quick actions sit at the end of the lazily built staff Home list.
Future<void> _scrollToQuickAction(WidgetTester tester, String label) async {
  await tester.scrollUntilVisible(
    find.text(label),
    300,
    scrollable: find.byType(Scrollable).last,
  );
  await _settle(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // flutter_secure_storage has no test implementation; make it a no-op so
    // the AI key store resolves to "no key" instantly under fake-async.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
  });

  test('scribe: with AI off, everything lands in the HPI, editable', () async {
    final container = await _container();
    addTearDown(container.dispose);

    final result = await container
        .read(clinicalScribeProvider)
        .structure(
          'Sore throat 3 days, no fever. Likely viral. Rest + fluids.',
        );

    expect(result, isA<Ok<ScribeDraft>>());
    final draft = (result as Ok<ScribeDraft>).value;
    expect(draft.usedAi, isFalse);
    expect(draft.hpi, contains('Sore throat'));
    expect(draft.toNoteBody(), contains('History of present illness'));
  });

  test('scribe: empty input is a validation error', () async {
    final container = await _container();
    addTearDown(container.dispose);

    final result = await container
        .read(clinicalScribeProvider)
        .structure('   ');
    expect(result, isA<Err<ScribeDraft>>());
  });

  test('production scribe never substitutes an offline AI draft', () async {
    final container = await _container(mode: AppMode.production);
    addTearDown(container.dispose);

    final result = await container
        .read(clinicalScribeProvider)
        .structure('Sore throat for three days.');

    expect(result, isA<Err<ScribeDraft>>());
    expect(
      (result as Err<ScribeDraft>).failure.message,
      contains('live provider'),
    );
  });

  test('staff patient summary generates for an explicit patient id', () async {
    final container = await _container();
    addTearDown(container.dispose);

    // Use a patient assigned to the signed-in clinician; chart access is
    // intentionally denied for arbitrary patient ids.
    final staffId = container.read(currentUserProvider)!.id;
    final appointments = await container
        .read(appointmentRepositoryProvider)
        .forStaffInRange(staffId, DateTime(2000), DateTime(2100));
    final id = appointments.valueOrNull!.first.patientId;

    final summary = await container.read(
      chartPatientSummaryProvider(id).future,
    );
    expect(summary.patientId, id);
    expect(summary.summaryMarkdown, isNotEmpty);
  });

  testWidgets('AI Scribe quick action → structure → save writes a note', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 2800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
    addTearDown(container.dispose);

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

    await _scrollToQuickAction(tester, 'AI Scribe');
    await tester.tap(find.text('AI Scribe'));
    await _settle(tester);
    expect(find.textContaining('Scribe a visit note for'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'a');
    await _settle(tester);
    await tester.tap(
      // Scoped to the sheet: the dashboard behind it has ListTiles of its own.
      find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(ListTile),
          )
          .first,
      warnIfMissed: false,
    );
    await _settle(tester);

    // Scribe screen.
    expect(find.widgetWithText(AppBar, 'AI Clinical Scribe'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).first,
      'Follow-up hypertension. BP controlled. Continue amlodipine.',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Structure with AI'));
    await _settle(tester);

    expect(find.text('Structured note'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save as visit note'));
    await _settle(tester);
    expect(find.textContaining('Saved to the patient record'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
