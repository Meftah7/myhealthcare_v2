// Synthetic document fixtures: local reading and checks, and the rule that only
// documents MyHealth issued (verified on this device) are explained.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart'
    show BooleanExpressionOperators, OrderingTerm, Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/settings/ui_prefs.dart';
import 'package:myhealthcare/app/theme/theme.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/db/app_database.dart';
import 'package:myhealthcare/domain/enums.dart';
import 'package:myhealthcare/domain/repositories/export_repository.dart';
import 'package:myhealthcare/features/ai_chat/application/assistant_actions.dart';
import 'package:myhealthcare/features/ai_chat/application/care_navigator.dart';
import 'package:myhealthcare/features/ai_chat/application/document_attachment.dart';
import 'package:myhealthcare/features/ai_chat/application/document_verifier.dart';
import 'package:myhealthcare/features/ai_chat/presentation/care_navigator_panel.dart';
import 'package:myhealthcare/features/auth/application/session.dart';
import 'package:myhealthcare/l10n/app_localizations.dart';
import 'package:myhealthcare/services/ai/report_ai_client.dart';
import 'package:myhealthcare/services/documents/document_text.dart';
import 'package:pdf/widgets.dart' as pw;

import '../support/fake_report_ai.dart';
import '../support/sessions.dart';

late AppDatabase _db;

Future<ProviderContainer> _patient({
  ReportAiClient? client,
  List<Override> overrides = const [],
}) async {
  final (c, db) = await seededContainer(
    overrides: [
      if (client != null) reportAiClientProvider.overrideWithValue(client),
      ...overrides,
    ],
  );
  _db = db;
  await signInAs(c, 'patient3@myhealth.demo');
  return c;
}

Future<void> _settle() async {
  for (var i = 0; i < 40; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Uint8List _fixture(String name) =>
    File('test/fixtures/documents/$name').readAsBytesSync();

Future<Uint8List> _pdf(List<String> lines) => pw.Document()
    .let(
      (d) => d
        ..addPage(
          pw.Page(
            build: (_) =>
                pw.Column(children: [for (final l in lines) pw.Text(l)]),
          ),
        ),
    )
    .save();

extension<T> on T {
  R let<R>(R Function(T) f) => f(this);
}

const _txt =
    'SYNTHETIC TEST REPORT\nHbA1c 7.9 % 4.0-5.6 High\n'
    'Comment: HbA1c above the reference range.';

Uint8List get _txtBytes => Uint8List.fromList(utf8.encode(_txt));

Future<int> _uploads() async =>
    (await (_db.select(_db.medicalRecords)
              ..where((r) => r.uploadedByPatient.equals(true))
              ..orderBy([(r) => OrderingTerm.desc(r.createdAt)]))
            .get())
        .length;

/// Every status the attachment passed through.
List<AttachmentStatus> _track(ProviderContainer c) {
  final seen = <AttachmentStatus>[];
  c.listen<ChatAttachment?>(documentAttachmentProvider, (_, next) {
    if (next != null && (seen.isEmpty || seen.last != next.status)) {
      seen.add(next.status);
    }
  });
  return seen;
}

/// Pumps with real time passing until [done] holds, or fails after [limit].
Future<void> _waitUntil(
  WidgetTester tester,
  bool Function() done, {
  Duration limit = const Duration(seconds: 10),
}) async {
  final end = DateTime.now().add(limit);
  while (!done()) {
    if (DateTime.now().isAfter(end))
      fail('Timed out after ${limit.inSeconds}s');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

const _refusal =
    "I'm sorry, but I can only analyze official documents issued by MyHealth.";

/// Registers [bytes] as a PDF this app exported for one of [patientId]'s lab
/// results — what patient_documents.dart records when it builds one.
Future<String> _exported(
  ProviderContainer c,
  Uint8List bytes, {
  String? patientId,
  bool arabic = false,
}) async {
  final owner = patientId ?? c.read(currentUserProvider)!.id;
  final labs =
      await (_db.select(_db.medicalRecords)..where(
            (r) =>
                r.patientId.equals(owner) &
                r.recordType.equalsValue(RecordType.labResult) &
                r.uploadedByPatient.equals(false),
          ))
          .get();
  for (final lab in labs) {
    final values = await (_db.select(
      _db.labValues,
    )..where((v) => v.recordId.equals(lab.id))).get();
    if (values.isEmpty) continue;
    await recordExportFingerprint(
      c.read(accessPolicyProvider),
      bytes: bytes,
      document: ExportDocument.recordSummary,
      entityId: lab.id,
      patientId: owner,
      arabic: arabic,
    );
    return lab.id;
  }
  fail('The seeded patient has no lab result with values.');
}

void main() {
  test('picking reads the file but never asks for a summary', () async {
    final fake = FakeReportAiClient();
    final c = await _patient(client: fake);
    final seen = _track(c);
    final before = await _uploads();
    await c
        .read(documentAttachmentProvider.notifier)
        .attach('panel.txt', _txtBytes);
    final a = c.read(documentAttachmentProvider)!;
    expect(a.status, AttachmentStatus.ready);
    expect(a.canSummarize, isTrue);
    expect(a.charCount, _txt.length);
    expect(a.format, DocumentFormat.txt);
    expect(seen, [
      AttachmentStatus.validating,
      AttachmentStatus.reading,
      AttachmentStatus.ready,
    ]);
    expect(fake.summaries, isEmpty);
    expect(await _uploads(), before, reason: 'not saved until Summarize');
    expect(c.read(careNavigatorProvider).messages, hasLength(1));
  });

  test('each format is read for real before anything is sent', () async {
    final c = await _patient(client: FakeReportAiClient());
    final attachment = c.read(documentAttachmentProvider.notifier);
    for (final (name, bytes, snippet) in [
      ('report.pdf', await _pdf(['HbA1c 7.9 % H (4.0-5.6)']), 'HbA1c 7.9 % H'),
      ('report.docx', _fixture('synthetic-report.docx'), 'HbA1c | 7.9 % H'),
      ('report.doc', _fixture('synthetic-report.doc'), 'HbA1c | 7.9 % H'),
      ('report.txt', _txtBytes, 'HbA1c 7.9 % H'),
    ]) {
      await attachment.attach(name, bytes);
      final a = c.read(documentAttachmentProvider)!;
      expect(a.status, AttachmentStatus.ready, reason: name);
      expect(a.charCount, greaterThan(snippet.length), reason: name);
    }
  });

  test('bad files fail with a reason and cannot be summarized', () async {
    final fake = FakeReportAiClient();
    final c = await _patient(client: fake);
    final attachment = c.read(documentAttachmentProvider.notifier);
    for (final (name, bytes, problem) in [
      ('empty.pdf', Uint8List(0), DocumentProblem.empty),
      (
        'big.pdf',
        Uint8List(maxDocumentBytes + 1)..setAll(0, '%PDF-1.7'.codeUnits),
        DocumentProblem.tooLarge,
      ),
      (
        'virus.pdf',
        Uint8List.fromList([0x4D, 0x5A, 1, 2, 3, 4]),
        DocumentProblem.executable,
      ),
      (
        'locked.docx',
        _fixture('synthetic-locked.docx'),
        DocumentProblem.encrypted,
      ),
      (
        'locked.doc',
        _fixture('synthetic-locked.doc'),
        DocumentProblem.encrypted,
      ),
      (
        'sheet.xlsx',
        Uint8List.fromList([1, 2, 3]),
        DocumentProblem.unsupportedType,
      ),
    ]) {
      await attachment.attach(name, bytes);
      final a = c.read(documentAttachmentProvider)!;
      expect(a.status, AttachmentStatus.failed, reason: name);
      expect(a.documentProblem, problem, reason: name);
      expect(a.canSummarize, isFalse, reason: name);
      await attachment.send();
    }
    expect(fake.summaries, isEmpty);
  });

  test('replacing a file while it is read keeps only the new one', () async {
    final c = await _patient(client: FakeReportAiClient());
    final attachment = c.read(documentAttachmentProvider.notifier);
    final slow = Completer<ExtractedDocument>();
    attachment.reader = ({required fileName, required bytes}) =>
        fileName == 'old.txt'
        ? slow.future
        : readDocument(fileName: fileName, bytes: bytes);
    unawaited(attachment.attach('old.txt', _txtBytes));
    await _settle();
    expect(
      c.read(documentAttachmentProvider)!.status,
      AttachmentStatus.reading,
    );
    await attachment.attach('new.txt', _txtBytes);
    slow.complete(
      const ExtractedDocument(
        format: DocumentFormat.txt,
        text: 'late',
        complete: true,
      ),
    );
    await _settle();
    final a = c.read(documentAttachmentProvider)!;
    expect(a.fileName, 'new.txt');
    expect(a.charCount, _txt.length);
  });

  test(
    'restarting the chat or signing out discards a summary in flight',
    () async {
      for (final stop in ['reset', 'logout']) {
        final fake = FakeReportAiClient()..hold = Completer();
        final c = await _patient(client: fake);
        final attachment = c.read(documentAttachmentProvider.notifier);
        await attachment.attach('panel.txt', _txtBytes);
        unawaited(attachment.send());
        await _settle();
        if (stop == 'reset') {
          c.read(careNavigatorProvider.notifier).reset();
        } else {
          await c.read(sessionProvider.notifier).logout();
        }
        fake.hold!.complete();
        await _settle();
        expect(c.read(documentAttachmentProvider), isNull, reason: stop);
        expect(
          c.read(careNavigatorProvider).messages,
          hasLength(1),
          reason: stop,
        );
      }
    },
  );

  test('another account never sees the attachment or its result', () async {
    final fake = FakeReportAiClient()..hold = Completer();
    final c = await _patient(client: fake);
    final attachment = c.read(documentAttachmentProvider.notifier);
    await attachment.attach('panel.txt', _txtBytes);
    unawaited(attachment.send());
    await _settle();
    await signInAs(c, 'patient1@myhealth.demo');
    fake.hold!.complete();
    await _settle();
    expect(c.read(currentUserProvider)!.email, 'patient1@myhealth.demo');
    expect(c.read(documentAttachmentProvider), isNull);
    expect(c.read(careNavigatorProvider).messages, hasLength(1));
  });

  test(
    'a file MyHealth did not issue is refused: nothing saved, nothing sent',
    () async {
      final fake = FakeReportAiClient();
      final c = await _patient(client: fake);
      final seen = _track(c);
      final before = await _uploads();
      final attachment = c.read(documentAttachmentProvider.notifier);
      await attachment.attach('panel.txt', _txtBytes);
      await attachment.send();
      await _settle();
      expect(
        seen,
        containsAllInOrder([
          AttachmentStatus.ready,
          AttachmentStatus.summarizing,
        ]),
      );
      expect(fake.records, isEmpty);
      expect(fake.summaries, isEmpty);
      expect(fake.topics, isEmpty);
      expect(await _uploads(), before, reason: 'an outside file is not saved');
      expect(c.read(documentAttachmentProvider), isNull);
      final reply = c.read(careNavigatorProvider).messages.last;
      expect(reply.text, startsWith(_refusal));
      expect(reply.actions, [AssistantAction.openSickLeave]);
      expect(c.read(careNavigatorProvider).report, isNull);
    },
  );

  test(
    'a PDF this app exported is verified and explained from its record',
    () async {
      final fake = FakeReportAiClient();
      final c = await _patient(client: fake);
      final bytes = await _pdf(['Synthetic export', 'HbA1c 7.9 % High']);
      final recordId = await _exported(c, bytes);
      final attachment = c.read(documentAttachmentProvider.notifier);
      await attachment.attach('my-lab-results.pdf', bytes);
      await attachment.send();
      await _settle();

      final sent = fake.records.single;
      expect(sent.facts.type, 'releasedLabReport');
      expect(sent.arabic, isNull, reason: "the document's own language");
      expect(sent.facts.content['tests'] as List, isNotEmpty);
      // Only the record's facts leave the device: no name, ID or file text.
      final json = jsonEncode(sent.facts.toJson());
      final me = c.read(currentUserProvider)!;
      for (final private in [
        me.fullName,
        me.id,
        recordId,
        'Synthetic export',
      ]) {
        expect(json, isNot(contains(private)), reason: private);
      }
      final state = c.read(careNavigatorProvider);
      expect(state.reportContext!.verified, isNotNull);
      expect(state.messages.last.text, contains('I have reviewed your'));
      expect(state.messages.last.kind, ChatKind.live);

      // A follow-up stays with this document.
      c.read(careNavigatorProvider.notifier).send('Is anything abnormal?');
      await _settle();
      expect(fake.records.last.question, 'Is anything abnormal?');
      expect(fake.records.last.facts.type, 'releasedLabReport');
    },
  );

  test("an edited copy, and another patient's document, are refused", () async {
    final fake = FakeReportAiClient();
    final c = await _patient(client: fake);
    final attachment = c.read(documentAttachmentProvider.notifier);
    final bytes = await _pdf(['Synthetic export', 'HbA1c 7.9 % High']);
    await _exported(c, bytes);
    // One byte added: no longer the file MyHealth built.
    await attachment.attach('edited.pdf', Uint8List.fromList([...bytes, 0x0a]));
    await attachment.send();
    await _settle();
    expect(
      c.read(careNavigatorProvider).messages.last.text,
      startsWith(_refusal),
    );

    final other = await (_db.select(
      _db.users,
    )..where((u) => u.email.equals('patient1@myhealth.demo'))).getSingle();
    final theirs = await _pdf(['Another patient', 'Glucose 5.0 mmol/L']);
    await _exported(c, theirs, patientId: other.id);
    await attachment.attach('theirs.pdf', theirs);
    await attachment.send();
    await _settle();
    final reply = c.read(careNavigatorProvider).messages.last;
    expect(reply.text, startsWith(_refusal));
    expect(reply.note, contains('not linked'));
    expect(fake.records, isEmpty);
  });

  test(
    'an Arabic document is explained in Arabic, an English one in English',
    () async {
      final fake = FakeReportAiClient();
      final c = await _patient(client: fake);
      final attachment = c.read(documentAttachmentProvider.notifier);
      final ar = await _pdf(['Arabic export']);
      await _exported(c, ar, arabic: true);
      await attachment.attach('ar.pdf', ar);
      await attachment.send();
      await _settle();
      expect(fake.records.last.facts.language, 'ar');
      expect(c.read(careNavigatorProvider).messages.last.arabic, isTrue);

      final en = await _pdf(['English export']);
      await _exported(c, en);
      await attachment.attach('en.pdf', en);
      await attachment.send();
      await _settle();
      expect(fake.records.last.facts.language, 'en');
      expect(c.read(careNavigatorProvider).messages.last.arabic, isFalse);
    },
  );

  test('a failed explanation can be retried', () async {
    final fake = FakeReportAiClient()
      ..failNext = const ReportAiException(ReportAiFailureKind.timeout);
    final c = await _patient(client: fake);
    final bytes = await _pdf(['Retry export']);
    await _exported(c, bytes);
    final attachment = c.read(documentAttachmentProvider.notifier);
    await attachment.attach('retry.pdf', bytes);
    await attachment.send();
    await _settle();
    final failed = c.read(careNavigatorProvider).messages.last;
    expect(failed.kind, ChatKind.error);
    await c.read(careNavigatorProvider.notifier).retry(failed.retryQuestion!);
    await _settle();
    expect(fake.records, hasLength(2));
    expect(c.read(careNavigatorProvider).messages.last.kind, ChatKind.live);
  });

  test('double tap on Summarize explains once', () async {
    final fake = FakeReportAiClient()..hold = Completer();
    final c = await _patient(client: fake);
    final bytes = await _pdf(['Double tap export']);
    await _exported(c, bytes);
    final attachment = c.read(documentAttachmentProvider.notifier);
    await attachment.attach('twice.pdf', bytes);
    unawaited(attachment.send());
    unawaited(attachment.send());
    await _settle();
    fake.hold!.complete();
    await _settle();
    expect(fake.records, hasLength(1));
  });

  test(
    'without the AI service: a verified document says so; an outside file is still refused',
    () async {
      final c = await _patient();
      final bytes = await _pdf(['Offline export']);
      await _exported(c, bytes);
      final attachment = c.read(documentAttachmentProvider.notifier);
      await attachment.attach('offline.pdf', bytes);
      await attachment.send();
      await _settle();
      expect(
        c.read(careNavigatorProvider).messages.last.kind,
        ChatKind.unavailable,
      );
      await attachment.attach('panel.txt', _txtBytes);
      await attachment.send();
      await _settle();
      expect(
        c.read(careNavigatorProvider).messages.last.text,
        startsWith(_refusal),
      );
    },
  );

  test(
    'Explain in Records: a clinic record is explained, an uploaded one refused',
    () async {
      final fake = FakeReportAiClient();
      final c = await _patient(client: fake);
      final labId = await _exported(c, await _pdf(['Records explain']));
      final lab =
          (await c.read(recordRepositoryProvider).byId(labId)).valueOrNull!;
      final navigator = c.read(careNavigatorProvider.notifier);
      await navigator.explainDocument(
        lab.copyWith(title: 'Unsaved screen title'),
      );
      await _settle();
      expect(fake.records.single.facts.type, 'releasedLabReport');
      expect(fake.records.single.facts.content['panel'], lab.title);
      expect(c.read(careNavigatorProvider).reportContext!.verified, isNotNull);

      // The stored record determines whether it came from outside MyHealth.
      await (_db.update(_db.medicalRecords)..where((r) => r.id.equals(labId)))
          .write(const MedicalRecordsCompanion(uploadedByPatient: Value(true)));
      await navigator.explainDocument(lab);
      await _settle();
      final reply = c.read(careNavigatorProvider).messages.last;
      expect(reply.text, startsWith(_refusal));
      expect(reply.note, contains('not issued by MyHealth'));
      expect(fake.records, hasLength(1));
    },
  );

  for (final (label, size, locale) in [
    ('phone, Arabic', const Size(320, 640), 'ar'),
    ('desktop, English', const Size(1366, 768), 'en'),
  ]) {
    testWidgets('the attachment card is usable — $label', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (call) async => null,
          );
      final requests = <({String path, Object? body})>[];
      final client = GatewayReportAiClient(
        origin: 'https://example.invalid',
        token: 'synthetic-test-token',
        allowLegacyText: false,
        dio: Dio()
          ..interceptors.add(
            InterceptorsWrapper(
              onRequest: (request, handler) async {
                if (request.path == '/v1/health') {
                  handler.resolve(
                    Response(
                      requestOptions: request,
                      statusCode: 200,
                      data: {'ready': true, 'careGuide': true},
                    ),
                  );
                  return;
                }
                requests.add((path: request.path, body: request.data));
                handler.resolve(
                  Response(
                    requestOptions: request,
                    statusCode: 200,
                    data:
                        request.path == '/v1/assistant/document/explain-record'
                        ? {
                            'status': 'success',
                            'message': 'I have reviewed your lab report.',
                            'sections': [
                              {
                                'type': 'summary',
                                'title': 'What does your document say?',
                                'content': 'Your report lists your results.',
                              },
                            ],
                            'quotes': [
                              'Recorded synthetic result for this test.',
                            ],
                            'health_status': {
                              'level': 'insufficient_information',
                            },
                            'actions': [
                              {'type': 'navigate', 'target_id': 'open_records'},
                            ],
                            'lang': 'en',
                            'source': 'deepseek',
                          }
                        : request.path == '/v1/assistant/document/summarize'
                        ? {
                            'overview': 'A laboratory report.',
                            'points': [
                              'The document lists HbA1c 7.9 % as High.',
                            ],
                            'quotes': ['HbA1c 7.9 % High'],
                            'readable': true,
                            'coverage': {
                              'sourceChars': 40,
                              'processedChars': 40,
                              'complete': true,
                            },
                            'source': 'deepseek',
                          }
                        : request.path == '/v1/assistant'
                        ? {
                            'message': 'You can book from Book Appointment.',
                            'actions': [
                              {
                                'type': 'navigate',
                                'target_id': 'book_appointment',
                              },
                            ],
                            'status': 'success',
                            'source': 'deepseek',
                          }
                        : {
                            'answer': 'General explanation',
                            'source': 'deepseek',
                          },
                  ),
                );
              },
            ),
          ),
      );
      final c = (await tester.runAsync(() async {
        final bytes = await _pdf([
          'Synthetic patient Alex TEST-CPR-998877',
          'HbA1c 7.9 % High',
        ]);
        final container = await _patient(
          client: client,
          overrides: [
            assistantDocumentPickerProvider.overrideWithValue(
              () async => (
                name: 'synthetic-report.pdf',
                size: bytes.length,
                readBytes: () async => bytes,
              ),
            ),
          ],
        );
        await container.read(localeProvider.notifier).set(Locale(locale));
        await _exported(container, bytes);
        return container;
      }))!;
      var disposed = false;
      addTearDown(() {
        if (!disposed) c.dispose();
      });
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            locale: Locale(locale),
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: CareNavigatorPanel()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('assistant-attach')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      final summarize = find.byKey(const ValueKey('attachment-summarize'));
      await _waitUntil(tester, () => summarize.evaluate().isNotEmpty);
      expect(
        find.byKey(const ValueKey('assistant-attachment')),
        findsOneWidget,
      );
      expect(find.text('synthetic-report.pdf'), findsOneWidget);
      expect(summarize, findsOneWidget);
      expect(tester.takeException(), isNull);
      if (locale == 'ar') {
        expect(Directionality.of(tester.element(summarize)), TextDirection.rtl);
        expect(find.textContaining('جاهز'), findsOneWidget);
      } else {
        expect(find.textContaining('Ready'), findsOneWidget);
      }

      await tester.runAsync(() async {
        await tester.tap(summarize);
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await _waitUntil(
        tester,
        () =>
            requests.isNotEmpty &&
            find
                .byKey(const ValueKey('assistant-attachment'))
                .evaluate()
                .isEmpty,
      );
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 80));
      }
      // The file is one this app exported, so MyHealth AI explains the
      // record's facts — never the file or its text, never the name or CPR.
      expect(requests.map((r) => r.path), [
        '/v1/assistant/document/explain-record',
      ]);
      final explained = jsonEncode(requests.first.body);
      expect((requests.first.body as Map)['type'], 'releasedLabReport');
      for (final private in [
        '998877',
        'Alex',
        c.read(currentUserProvider)!.fullName,
      ]) {
        expect(explained, isNot(contains(private)), reason: private);
      }
      final replyText = find.byWidgetPredicate(
        (widget) =>
            widget is SelectableText &&
            widget.textSpan?.text == 'I have reviewed your lab report.',
      );
      expect(replyText, findsOneWidget);
      final reply = tester.widget<SelectableText>(replyText);
      final spans = reply.textSpan!.children!.whereType<TextSpan>();
      expect(
        spans
            .singleWhere(
              (span) => span.text == 'What does your document say?\n',
            )
            .style
            ?.fontWeight,
        FontWeight.w700,
      );
      expect(reply.textDirection, TextDirection.ltr);
      expect(find.byType(ExpansionTile), findsNothing);
      expect(
        find.text('Recorded synthetic result for this test.'),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('assistant-attachment')), findsNothing);
      expect(
        find.textContaining(locale == 'ar' ? 'المستند:' : 'Document:'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.enterText(
        find.byKey(const ValueKey('assistant-input')),
        'My CPR is TEST-CPR-998877. How do I book an appointment?',
      );
      await tester.tap(find.byKey(const ValueKey('assistant-send')));
      await _waitUntil(tester, () => requests.length >= 2);
      expect(requests, hasLength(2));
      // An app question goes to MyHealth AI: the typed CPR is redacted, and
      // nothing from the document is sent — only that one is open.
      expect(requests.last.path, '/v1/assistant');
      final body = (requests.last.body as Map).cast<String, Object?>();
      expect(body['role'], 'patient');
      expect(body['context'], {'hasDocument': true});
      final sent = jsonEncode(body);
      for (final private in ['998877', 'Alex', '7.9', 'HbA1c']) {
        expect(sent, isNot(contains(private)), reason: private);
      }
      expect(body['message'], contains('How do I book an appointment?'));

      await tester.pumpWidget(const SizedBox());
      c.dispose();
      disposed = true;
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
