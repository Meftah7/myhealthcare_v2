// The assistant's document conversation: a summary of a record already in
// Records, factual follow-up lookups (quotes, bounded history, the current
// question sent once), medical follow-ups refused, honest failures with
// retry, authorization before anything is sent, and context clearing. The
// AI service is a fake client (mocked contract) — not a live-provider test.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/data/db/app_database.dart';
import 'package:myhealthcare/domain/entities/entities.dart';
import 'package:myhealthcare/features/ai_chat/application/assistant_actions.dart';
import 'package:myhealthcare/features/ai_chat/application/assistant_policy.dart';
import 'package:myhealthcare/features/ai_chat/application/care_navigator.dart';
import 'package:myhealthcare/features/auth/application/session.dart';
import 'package:myhealthcare/services/ai/report_ai_client.dart';

import '../support/fake_report_ai.dart';
import '../support/sessions.dart';

/// SYNTHETIC TEST REPORT text attached to a real seeded record.
const _report =
    'SYNTHETIC TEST REPORT\nHbA1c 7.9 % H (4.0–5.6)\nGlucose 140 mg/dL high';

late AppDatabase _db;

Future<MedicalRecord> _ownRecord(String email) async {
  final user = await (_db.select(
    _db.users,
  )..where((u) => u.email.equals(email))).getSingle();
  final r = await (_db.select(
    _db.medicalRecords,
  )..where((r) => r.patientId.equals(user.id))).get().then((l) => l.first);
  return MedicalRecord(
    id: r.id,
    patientId: r.patientId,
    recordType: r.recordType,
    title: r.title,
    occurredAt: r.occurredAt,
    createdAt: r.createdAt,
    extractedText: _report,
  );
}

Future<ProviderContainer> _signedIn({ReportAiClient? client}) async {
  final (c, db) = await seededContainer(
    overrides: [
      if (client != null) reportAiClientProvider.overrideWithValue(client),
    ],
  );
  _db = db;
  await signInAs(c, 'patient3@myhealth.demo');
  return c;
}

/// Lets queued async work (readiness checks, fake replies) finish.
Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

ChatMessage _last(ProviderContainer c) =>
    c.read(careNavigatorProvider).messages.last;

Future<ChatMessage> _say(ProviderContainer c, String text) async {
  c.read(careNavigatorProvider.notifier).send(text);
  await _settle();
  return _last(c);
}

void main() {
  group('Care Navigator report privacy', () {
    test(
      'local summary, quotes and scoped explanations remain separate',
      () async {
        final fake = FakeReportAiClient();
        final c = await _signedIn(client: fake);
        final nav = c.read(careNavigatorProvider.notifier);
        final record = await _ownRecord('patient3@myhealth.demo');
        await nav.showLocalAttachment(
          id: record.id,
          title: record.title,
          text: _report,
          partial: false,
        );

        final state = c.read(careNavigatorProvider);
        expect(state.report?.id, record.id);
        expect(
          state.messages.where((m) => m.kind == ChatKind.summary),
          hasLength(1),
        );
        final summary = state.messages
            .singleWhere((message) => message.kind == ChatKind.summary)
            .reportSummary!;
        expect(summary.findings.join(' '), contains('140 mg/dL'));
        expect(state.messages.last.kind, ChatKind.live);
        expect(fake.topics.single.topic, CareGuideTopic.hba1c);
        final result = await _say(
          c,
          'What value does the document list for HbA1c?',
        );
        expect(result.kind, ChatKind.summary);
        expect(result.quotes, contains('HbA1c 7.9 % H (4.0–5.6)'));
        expect(fake.asked, isEmpty);
        expect(fake.explained, isEmpty);
        expect(fake.chats, isEmpty);
        expect(fake.summaries, isEmpty);
      },
    );

    test(
      'privacy distinguishes a live explanation from a cached one',
      () async {
        final fake = FakeReportAiClient();
        final c = await _signedIn(client: fake);
        final nav = c.read(careNavigatorProvider.notifier);
        await nav.showLocalAttachment(
          id: 'first',
          title: 'Synthetic hash 1',
          text: 'Hemoglobin 10.4 g/dL Low',
          partial: false,
        );
        expect(
          (await _say(
            c,
            'Does DeepSeek read the scanned PDF I just uploaded?',
          )).text,
          contains('only a general question about hemoglobin'),
        );

        fake.guide = (text: 'General hemoglobin explanation', cached: true);
        await nav.showLocalAttachment(
          id: 'second',
          title: 'Synthetic hash 2',
          text: 'Hemoglobin 13.2 g/dL',
          partial: false,
        );
        expect(_last(c).kind, ChatKind.cached);
        final replies = c.read(careNavigatorProvider).messages;
        expect(
          replies.where((m) => m.kind == ChatKind.summary).single.text,
          contains('13.2'),
        );
        expect(replies.any((m) => m.text.contains('10.4')), isFalse);
        expect(
          (await _say(c, 'DeepSeek?')).text,
          contains('did not contact DeepSeek'),
        );
        expect(
          fake.topics.map((r) => r.topic),
          everyElement(CareGuideTopic.hemoglobin),
        );
      },
    );

    test('the exact DeepSeek questions describe what actually happened, '
        'after a live and after a cached explanation', () async {
      final fake = FakeReportAiClient();
      final c = await _signedIn(client: fake);
      final nav = c.read(careNavigatorProvider.notifier);
      await nav.showLocalAttachment(
        id: 'live',
        title: 'Synthetic live report',
        text: 'Hemoglobin 10.4 g/dL Low',
        partial: false,
      );
      final live = (await _say(
        c,
        'Does DeepSeek read my document to give me a summary?',
      )).text;
      expect(live, contains('only a general question about hemoglobin'));
      expect(live, isNot(contains('10.4')));
      expect((await _say(c, 'DeepSeek?')).text, isNot(contains('10.4')));

      fake.guide = (text: 'General hemoglobin explanation', cached: true);
      await nav.showLocalAttachment(
        id: 'cached',
        title: 'Synthetic cached report',
        text: 'Hemoglobin 13.2 g/dL',
        partial: false,
      );
      expect(_last(c).kind, ChatKind.cached);
      for (final question in [
        'Does DeepSeek read my document to give me a summary?',
        'DeepSeek?',
      ]) {
        final reply = (await _say(c, question)).text;
        expect(reply, contains('did not contact DeepSeek'), reason: question);
        expect(reply, isNot(contains('13.2')), reason: question);
      }
      expect(
        fake.topics.map((r) => r.topic),
        everyElement(CareGuideTopic.hemoglobin),
      );
    });

    test('medical advice is declined locally', () async {
      final fake = FakeReportAiClient();
      final c = await _signedIn(client: fake);
      await c
          .read(careNavigatorProvider.notifier)
          .showLocalAttachment(
            id: 'local-report',
            title: 'Synthetic report',
            text: _report,
            partial: false,
          );
      for (final question in [
        'Is this result normal?',
        'Should I stop my medication?',
        'هل هذه النتيجة طبيعية؟',
      ]) {
        final message = await _say(c, question);
        expect(message.isMedicalRefusal, isTrue, reason: question);
        expect(message.text, AssistantText.medical(isArabicText(question)));
        expect(message.actions, contains(AssistantAction.bookAppointment));
      }
      expect(fake.topics, hasLength(1));
      expect(fake.asked, isEmpty);
    });

    test(
      'an outage retains the local report summary and retries only the topic',
      () async {
        final fake = FakeReportAiClient()
          ..failNext = const ReportAiException(ReportAiFailureKind.timeout);
        final c = await _signedIn(client: fake);
        final nav = c.read(careNavigatorProvider.notifier);
        await nav.showLocalAttachment(
          id: 'scan',
          title: 'Synthetic scan',
          text: '',
          partial: false,
          ocrAvailable: true,
          scannedText: {2: 'Hemoglobin 1O.4 g/dL'},
        );
        final messages = c.read(careNavigatorProvider).messages;
        final summary = messages.firstWhere((m) => m.kind == ChatKind.summary);
        expect(summary.text, contains('page 2'));
        expect(summary.text, isNot(contains('1O.4')));
        final failed = messages.last;
        expect(failed.kind, ChatKind.error);
        expect(failed.text, contains('DeepSeek is unavailable'));
        await nav.retry(
          failed.retryQuestion!,
          topic: failed.retryTopic,
          document: true,
        );
        expect(_last(c).kind, ChatKind.live);
        expect(
          fake.topics.map((r) => r.topic),
          everyElement(CareGuideTopic.hemoglobin),
        );
      },
    );

    test('another patient’s record is never sent', () async {
      final fake = FakeReportAiClient();
      final c = await _signedIn(client: fake);
      final foreign = await _ownRecord('patient1@myhealth.demo');
      await c.read(careNavigatorProvider.notifier).explainDocument(foreign);
      expect(c.read(careNavigatorProvider).report, isNull);
      expect(fake.topics, isEmpty);
    });

    test('leaving, resetting and logging out clear the context', () async {
      final c = await _signedIn(client: FakeReportAiClient());
      final nav = c.read(careNavigatorProvider.notifier);
      final record = await _ownRecord('patient3@myhealth.demo');
      await nav.explainDocument(record);
      nav.leaveReport();
      expect(c.read(careNavigatorProvider).reportContext, isNull);
      expect(c.read(careNavigatorProvider).messages, hasLength(1));
      await nav.explainDocument(record);
      await c.read(sessionProvider.notifier).logout();
      final state = c.read(careNavigatorProvider);
      expect(state.reportContext, isNull);
      expect(state.messages, hasLength(1));
    });
  });

  test('the on-device summary repeats facts and adds no meaning or advice', () {
    final text = explainDocumentOffline(
      'Gulf Diagnostics Lab\nFerritin 8 ng/mL L (15-150)\nGlucose 7.9 mmol/L H\n'
      'Comment: Ferritin below range.',
      title: 'Blood test',
    );
    expect(
      text,
      contains(
        'Ferritin 8 ng/mL L (15-150) — the document labels this result as Low',
      ),
    );
    expect(
      text,
      contains('The document states: “Comment: Ferritin below range.”'),
    );
    for (final added in [
      'iron stores',
      'healthcare professional',
      'means',
      'normal',
    ]) {
      expect(text.toLowerCase(), isNot(contains(added)), reason: added);
    }
  });

  test('a long lookup discloses that only part was searched', () {
    final note = clippedReportNote(30000);
    expect(note, contains('$kReportExplainLimit'));
    expect(note, contains('30000'));
  });
}
