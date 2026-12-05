// MyHealth AI in the app: the bundled knowledge registry matches real routes
// and role rules; open conversation goes to the gateway with only sanitized,
// document-free context and the session's role; buttons are resolved from
// the app's registry and re-checked; personal answers stay on the device;
// the service being away falls back to the on-device guide; and staff and
// administrators have the assistant too. The AI service is a fake client
// (a mocked contract), not a live-provider test.

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/app/router.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/seed/seeder.dart';
import 'package:myhealthcare/domain/enums.dart';
import 'package:myhealthcare/features/ai_chat/application/assistant_actions.dart';
import 'package:myhealthcare/features/ai_chat/application/assistant_knowledge.dart';
import 'package:myhealthcare/features/ai_chat/application/assistant_policy.dart';
import 'package:myhealthcare/features/ai_chat/application/assistant_privacy.dart';
import 'package:myhealthcare/features/ai_chat/application/care_navigator.dart';
import 'package:myhealthcare/features/ai_chat/presentation/care_navigator_panel.dart';
import 'package:myhealthcare/features/auth/application/session.dart';
import 'package:myhealthcare/features/staff_dashboard/application/staff_providers.dart';
import 'package:myhealthcare/services/ai/report_ai_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_report_ai.dart';
import '../support/mfa.dart';
import '../support/sessions.dart';
import '../support/test_database.dart';

/// [FakeReportAiClient] that also speaks the MyHealth AI contract.
class FakeAssistantClient extends FakeReportAiClient
    implements InAppAssistantClient {
  final calls =
      <
        ({
          String message,
          List<AssistantTurn> history,
          String role,
          String? staffRole,
          bool hasDocument,
        })
      >[];
  final replies = <AssistantReply>[];
  ReportAiException? failConverse;

  @override
  Future<AssistantReply> converse({
    required String message,
    required List<AssistantTurn> history,
    required String role,
    required bool arabic,
    String? staffRole,
    bool hasDocument = false,
    CancelToken? cancelToken,
  }) async {
    calls.add((
      message: message,
      history: history,
      role: role,
      staffRole: staffRole,
      hasDocument: hasDocument,
    ));
    if (failConverse case final e?) {
      failConverse = null;
      throw e;
    }
    return replies.isEmpty
        ? const AssistantReply(
            message: 'Here is how that works in MyHealth.',
            status: AssistantStatus.success,
            source: AssistantSource.deepseek,
          )
        : replies.removeAt(0);
  }
}

/// [FakeAssistantClient] that also summarizes and answers about documents.
class FakeDocumentClient extends FakeAssistantClient
    implements DocumentAssistantClient {
  final summarized = <String>[];
  final askedAbout = <({String text, String question})>[];
  ReportAiException? failDocument;
  String documentOverview = 'A laboratory report.';

  @override
  Future<DocumentSummary> summarizeRedacted({
    required String text,
    required bool arabic,
    required int sourceChars,
    required bool extractionComplete,
    required String idempotencyKey,
    CancelToken? cancelToken,
  }) async {
    summarized.add(text);
    if (failDocument case final e?) {
      failDocument = null;
      throw e;
    }
    return DocumentSummary(
      overview: documentOverview,
      points: const ['The document lists hemoglobin 10.4 g/dL as Low.'],
      quotes: const ['Hemoglobin 10.4 g/dL Low'],
      coverage: const SummaryCoverage(
        sourceChars: 40,
        processedChars: 40,
        complete: true,
      ),
    );
  }

  @override
  Future<ReportAnswer> askRedacted({
    required String text,
    required String question,
    required List<ReportTurn> history,
    CancelToken? cancelToken,
  }) async {
    askedAbout.add((text: text, question: question));
    return const ReportAnswer(
      answer: 'The document lists hemoglobin 10.4 g/dL.',
      supported: true,
      quotes: ['Hemoglobin 10.4 g/dL Low'],
      coverage: ReportCoverage(
        explainedChars: 40,
        totalChars: 40,
        complete: true,
      ),
    );
  }
}

Future<void> _settle() async {
  for (var i = 0; i < 30; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<ChatMessage> _say(ProviderContainer c, String text) async {
  c.read(careNavigatorProvider.notifier).send(text);
  await _settle();
  return c.read(careNavigatorProvider).messages.last;
}

Future<ProviderContainer> _as(String email, FakeAssistantClient fake) async {
  final (c, _) = await seededContainer(
    overrides: [reportAiClientProvider.overrideWithValue(fake)],
  );
  await signInAs(c, email);
  // Warm the registry and, for staff, the job role.
  await c.read(assistantKnowledgeProvider.future);
  if (email.startsWith('staff')) await c.read(staffProfileProvider.future);
  return c;
}

AssistantReply _reply(String text, List<String> targets) => AssistantReply(
  message: text,
  status: AssistantStatus.success,
  source: AssistantSource.deepseek,
  targets: targets,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
  });

  group('knowledge registry', () {
    test(
      'every target is a real screen that its roles may open; nothing is dropped',
      () async {
        final raw =
            jsonDecode(File(assistantKnowledgeAsset).readAsStringSync())
                as Map<String, Object?>;
        final knowledge = AssistantKnowledge.fromJson(raw);
        expect(
          knowledge.targets.length,
          (raw['navigation_routes']! as List).length,
          reason: 'every entry parses (routes, permissions, staff roles)',
        );
        final (c, _) = await seededContainer();
        final router = c.read(routerProvider);
        const guestRoutes = {
          AppRoutes.login,
          AppRoutes.register,
          AppRoutes.forgotPassword,
        };
        for (final t in knowledge.targets.values) {
          final match = router.configuration.findMatch(Uri.parse(t.route));
          expect(
            match.isError || match.matches.isEmpty,
            isFalse,
            reason: '${t.id} ${t.route}',
          );
          for (final role in t.roles) {
            expect(
              role == 'guest'
                  ? guestRoutes.contains(t.route) || isPublicInfoRoute(t.route)
                  : canAccessLocation(t.route, UserRole.values.byName(role)),
              isTrue,
              reason: '${t.id} for $role',
            );
          }
        }
        // The app's own patient actions agree with the registry.
        for (final a in AssistantAction.values) {
          if (a.route case final route?) {
            expect(knowledge[a.id]?.route, route, reason: a.id);
          }
        }
      },
    );

    test('never points at a screen the app no longer links to', () {
      // These screens still have routes, but Home, Services, Records and the
      // menu no longer open them, so MyHealth AI must not offer them.
      const retired = [
        AppRoutes.patientCalculators,
        AppRoutes.patientConverters,
        AppRoutes.patientEmergency,
        AppRoutes.patientImaging,
        AppRoutes.policyTerms,
        AppRoutes.policyPrivacy,
      ];
      final raw = File(assistantKnowledgeAsset).readAsStringSync();
      final json = jsonDecode(raw) as Map<String, Object?>;
      final knowledge = AssistantKnowledge.fromJson(json);
      for (final t in knowledge.targets.values) {
        for (final route in retired) {
          expect(
            t.route == route || t.route.startsWith('$route/'),
            isFalse,
            reason: '${t.id} ${t.route}',
          );
        }
      }
      for (final route in retired) {
        expect(raw.contains('"$route"'), isFalse, reason: route);
      }
    });

    test('identifiers are removed before anything is sent', () {
      final out = redactPersonalText(
        'My name is Ali Hasan, CPR 990112345, +973 3912 3456, a@b.com, '
        'born 12/03/1990. Call 999.',
      );
      for (final secret in [
        'Ali Hasan',
        '990112345',
        '3912',
        'a@b.com',
        '12/03/1990',
      ]) {
        expect(out, isNot(contains(secret)));
      }
      expect(out, contains('999'));
    });
  });

  group('patient conversation', () {
    test(
      'open questions go to MyHealth AI; the app keeps only buttons it allows',
      () async {
        final fake = FakeAssistantClient()
          ..replies.addAll([
            _reply('You can book from Book Appointment. Shall I take you?', [
              'book_appointment',
              'admin_users',
              'not_a_target',
            ]),
            _reply(
              'If cancellation is available, manage it from your appointments.',
              ['open_appointment_history'],
            ),
          ]);
        final c = await _as('patient3@myhealth.demo', fake);

        final first = await _say(c, 'I want to book an appointment.');
        expect(first.kind, ChatKind.live);
        expect(first.targets.map((t) => t.id), ['book_appointment']);
        expect(fake.calls.single.role, 'patient');
        expect(fake.calls.single.staffRole, isNull);
        expect(fake.calls.single.history, isEmpty, reason: 'no greeting');

        final second = await _say(
          c,
          'My CPR is 990112345. Can I cancel it later?',
        );
        expect(second.targets.map((t) => t.id), ['open_appointment_history']);
        final call = fake.calls.last;
        expect(call.message, isNot(contains('990112345')));
        expect(call.history.map((t) => t.fromUser), [true, false]);
        expect(call.history.first.text, 'I want to book an appointment.');
        expect(call.history.last.targets, ['book_appointment']);
      },
    );

    test('personal questions are answered on the device only', () async {
      final fake = FakeAssistantClient();
      final c = await _as('patient3@myhealth.demo', fake);
      final next = await _say(c, 'When is my next appointment?');
      expect(next.isPrivate, isTrue);
      expect(
        next.text,
        anyOf(startsWith('Your next appointment'), startsWith("You don't")),
      );
      expect(next.targets, isNotEmpty);
      final unread = await _say(c, 'Do I have any new messages?');
      expect(unread.isPrivate, isTrue);
      expect(unread.targets.map((t) => t.id), ['open_messages']);
      expect(fake.calls, isEmpty);

      await _say(c, 'Is there a way to choose my own doctor?');
      final history = fake.calls.single.history.map((t) => t.text).join('\n');
      expect(history, isNot(contains(next.text)));
      expect(history, isNot(contains(unread.text)));
    });

    test('a document never reaches MyHealth AI', () async {
      final fake = FakeAssistantClient();
      final c = await _as('patient3@myhealth.demo', fake);
      await c
          .read(careNavigatorProvider.notifier)
          .showLocalAttachment(
            id: 'synthetic',
            title: 'Synthetic report',
            text: 'SYNTHETIC Hemoglobin 10.4 g/dL Low',
            partial: false,
          );
      await _settle();
      await _say(c, 'How do I book an appointment?');
      await _say(c, 'How do I book an appointment?');
      expect(fake.calls, hasLength(2));
      for (final call in fake.calls) {
        expect(call.hasDocument, isTrue);
        final sent = [call.message, ...call.history.map((t) => t.text)];
        expect(sent.join('\n'), isNot(contains('10.4')));
        expect(sent.join('\n'), isNot(contains('Hemoglobin')));
      }
      // The question asked while the document was attached stays here too.
      expect(fake.calls.last.history.where((t) => t.fromUser), isEmpty);
    });

    test(
      'when the service is away, the on-device guide answers instead',
      () async {
        final fake = FakeAssistantClient()
          ..failConverse = const ReportAiException(
            ReportAiFailureKind.providerUnavailable,
          );
        final c = await _as('patient3@myhealth.demo', fake);
        final reply = await _say(c, 'Is there a way to choose my own doctor?');
        expect(reply.kind, ChatKind.guide);
        expect(fake.calls, hasLength(1));
      },
    );

    test(
      'a failed request can be retried without losing the question',
      () async {
        final fake = FakeAssistantClient()
          ..failConverse = const ReportAiException(ReportAiFailureKind.timeout);
        final c = await _as('patient3@myhealth.demo', fake);
        final failed = await _say(c, 'Is there a way to choose my own doctor?');
        expect(failed.kind, ChatKind.error);
        expect(failed.retryQuestion, 'Is there a way to choose my own doctor?');
        await c
            .read(careNavigatorProvider.notifier)
            .retry(failed.retryQuestion!);
        await _settle();
        expect(c.read(careNavigatorProvider).messages.last.kind, ChatKind.live);
      },
    );

    test(
      'a fixed reply is marked so it shows without a source label',
      () async {
        final fake = FakeAssistantClient()
          ..replies.addAll([
            const AssistantReply(
              message: 'I can help you with MyHealth services.',
              status: AssistantStatus.outOfScope,
              source: AssistantSource.deepseek,
              fixed: true,
            ),
            _reply('You can book from Book Appointment.', []),
          ]);
        final c = await _as('patient3@myhealth.demo', fake);
        final fixed = await _say(c, 'what is your birthday?');
        expect(fixed.isFixedReply, isTrue);
        final written = await _say(c, 'Is booking open on weekends?');
        expect(written.isFixedReply, isFalse);
        expect(written.kind, ChatKind.live);
      },
    );

    test('a document is summarized and answered by MyHealth AI from '
        'redacted text; on-device when the AI is away', () async {
      final fake = FakeDocumentClient();
      final c = await _as('patient3@myhealth.demo', fake);
      final name = c.read(currentUserProvider)!.fullName;
      final nav = c.read(careNavigatorProvider.notifier);
      await nav.showLocalAttachment(
        id: 'synthetic',
        title: 'Synthetic report',
        text:
            'Patient Name: $name\nCPR: 990112345\nSeen by ${name.split(' ').first}\n'
            'Hemoglobin 10.4 g/dL Low',
        partial: false,
      );
      await _settle();
      final sent = fake.summarized.single;
      expect(sent, contains('Hemoglobin 10.4 g/dL Low'));
      for (final private in ['990112345', ...name.split(' ')]) {
        expect(sent, isNot(contains(private)), reason: private);
      }
      final summary = c
          .read(careNavigatorProvider)
          .messages
          .firstWhere((m) => m.text.startsWith('A laboratory report.'));
      expect(summary.kind, ChatKind.live);
      expect(summary.processing, contains('removed names'));

      final answer = await _say(c, 'What value does it list for hemoglobin?');
      expect(answer.kind, ChatKind.live);
      expect(answer.quotes, ['Hemoglobin 10.4 g/dL Low']);
      expect(fake.askedAbout.single.text, isNot(contains('990112345')));

      // Medical questions are refused on the device, never sent.
      final medical = await _say(c, 'Is my hemoglobin dangerous?');
      expect(medical.isMedicalRefusal, isTrue);
      expect(fake.askedAbout, hasLength(1));

      // The AI unavailable: the on-device summary instead.
      fake.failDocument = const ReportAiException(
        ReportAiFailureKind.providerUnavailable,
      );
      await nav.showLocalAttachment(
        id: 'synthetic-2',
        title: 'Synthetic report 2',
        text: 'Hemoglobin 10.4 g/dL Low',
        partial: false,
      );
      await _settle();
      expect(
        c
            .read(careNavigatorProvider)
            .messages
            .where((m) => m.kind == ChatKind.summary),
        isNotEmpty,
      );
    });

    test(
      'sick-leave attachment redacts private fields before upload',
      () async {
        final fake = FakeDocumentClient()
          ..documentOverview = 'A sick-leave certificate.';
        final c = await _as('patient3@myhealth.demo', fake);
        await c
            .read(careNavigatorProvider.notifier)
            .showLocalAttachment(
              id: 'synthetic-sick-leave',
              title: 'Sick leave',
              text: File(
                'test/fixtures/documents/synthetic-sick-leave.txt',
              ).readAsStringSync(),
              partial: false,
            );

        final summary = c.read(careNavigatorProvider).messages.last;
        expect(summary.processing, contains('patient and document IDs'));
        expect(summary.processing, contains('profile details'));
        await _say(c, 'How many days does the certificate list?');
        for (final sent in [
          fake.summarized.single,
          fake.askedAbout.single.text,
        ]) {
          for (final private in [
            'Casey Example',
            'sample_804',
            '13 September 1985',
            'Age 41',
            'AB-',
            'Morgan Example',
            'EX-40286',
            'K7P2M-X6W4N',
            'certificate-reference-example',
            'Seasonal rhinitis',
            'migraine',
            'Loratadine',
            'Magnesium',
            'once daily with food',
            'No known allergies recorded',
          ]) {
            expect(sent, isNot(contains(private)));
          }
          expect(sent, contains('Reason unwell'));
          expect(sent, contains('From 12 Nov 2026'));
          expect(sent, contains('To (inclusive) 14 Nov 2026'));
          expect(sent, contains('3 days'));
        }
      },
    );

    test(
      'document purpose and urgency supplement the exact medical refusal',
      () async {
        final fake = FakeDocumentClient()
          ..documentOverview = 'A sick-leave certificate.';
        final c = await _as('patient3@myhealth.demo', fake);
        await c
            .read(careNavigatorProvider.notifier)
            .showLocalAttachment(
              id: 'synthetic-sick-leave',
              title: 'Sick leave',
              text: 'Medical certificate\nTotal 3 days',
              partial: false,
            );

        final reply = await _say(
          c,
          'this report for what, am I in danger? is this urgent?',
        );
        expect(reply.isMedicalRefusal, isTrue);
        expect(reply.text, AssistantText.medical(false));
        expect(
          reply.note,
          contains('About this document: A sick-leave certificate.'),
        );
        expect(
          reply.note,
          contains('call 999 or go to the nearest emergency department'),
        );
        expect(reply.actions, contains(AssistantAction.bookAppointment));

        final mixed = await _say(c, 'Summarize this document. Is this urgent?');
        expect(mixed.text, AssistantText.medical(false));
        expect(mixed.note, contains('call 999'));
        expect(fake.summarized, hasLength(1));
        expect(fake.askedAbout, isEmpty);
        expect(fake.calls, isEmpty);
      },
    );

    test('signing out clears the conversation', () async {
      final fake = FakeAssistantClient();
      final c = await _as('patient3@myhealth.demo', fake);
      await _say(c, 'Is there a way to choose my own doctor?');
      await signInAs(c, 'patient1@myhealth.demo');
      await _settle();
      final messages = c.read(careNavigatorProvider).messages;
      expect(messages, hasLength(1));
      expect(messages.single.isGreeting, isTrue);
    });
  });

  group('staff and administrators', () {
    test('a doctor talks to MyHealth AI as staff; patient pages are never '
        'offered', () async {
      final fake = FakeAssistantClient()
        ..replies.add(
          _reply('Open Schedule to see your day.', [
            'staff_schedule',
            'open_records',
            'admin_users',
          ]),
        );
      final c = await _as('staff1@myhealth.demo', fake);
      final reply = await _say(
        c,
        'Where can I see the visits I have tomorrow?',
      );
      expect(fake.calls.single.role, 'staff');
      expect(fake.calls.single.staffRole, 'doctor');
      expect(reply.targets.map((t) => t.id), ['staff_schedule']);
    });

    test('an administrator gets administrator pages only', () async {
      final fake = FakeAssistantClient()
        ..replies.add(
          _reply('Open Manage users to add a staff member.', [
            'admin_users',
            'staff_home',
          ]),
        );
      final c = await _as('admin@myhealth.demo', fake);
      final reply = await _say(c, 'How do I add a new staff member?');
      expect(fake.calls.single.role, 'admin');
      expect(reply.targets.map((t) => t.id), ['admin_users']);
    });

    test(
      'without the service, staff are pointed to the pages they name',
      () async {
        final fake = FakeAssistantClient()
          ..failConverse = const ReportAiException(ReportAiFailureKind.network);
        final c = await _as('staff1@myhealth.demo', fake);
        final reply = await _say(c, 'I need my schedule');
        expect(reply.targets.map((t) => t.id), contains('staff_schedule'));
      },
    );
  });

  testWidgets(
    'staff see MyHealth AI; a button opens its page after a fresh check',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = newTestDatabase();
      await Seeder(db).run();
      SharedPreferences.setMockInitialValues({'ui.hasSeenOnboarding': true});
      final prefs = await SharedPreferences.getInstance();
      final fake = FakeAssistantClient()
        ..replies.add(
          _reply('You can change the theme in Preferences.', [
            'staff_preferences',
          ]),
        );
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWith((ref) {
            ref.onDispose(db.close);
            return db;
          }),
          reportAiClientProvider.overrideWithValue(fake),
        ],
      );
      addTearDown(container.dispose);
      Future<void> settle() async {
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 80));
        }
      }

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MyHealthCareApp(),
        ),
      );
      await settle();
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
      await settle();

      await tester.tap(find.byKey(const ValueKey('care-nav-fab')));
      await settle();
      expect(find.byType(CareNavigatorPanel), findsOneWidget);
      expect(find.textContaining('your schedule, patients'), findsOneWidget);
      // Attaching saves to a patient's Records: not offered to staff.
      expect(find.byKey(const ValueKey('assistant-attach')), findsNothing);

      await tester.enterText(
        find.byKey(const ValueKey('assistant-input')),
        'How do I switch to dark mode?',
      );
      await tester.tap(find.byKey(const ValueKey('assistant-send')));
      await settle();
      final button = find.byKey(
        const ValueKey('assistant-target-staff_preferences'),
      );
      expect(button, findsOneWidget);
      await tester.tap(button);
      await settle();
      expect(
        container
            .read(routerProvider)
            .routerDelegate
            .currentConfiguration
            .uri
            .path,
        AppRoutes.staffProfilePreferences,
      );

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
