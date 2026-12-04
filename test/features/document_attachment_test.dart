// Synthetic document fixtures exercise local reading and the generic guide.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/settings/ui_prefs.dart';
import 'package:myhealthcare/app/theme/theme.dart';
import 'package:myhealthcare/data/db/app_database.dart';
import 'package:myhealthcare/features/ai_chat/application/care_navigator.dart';
import 'package:myhealthcare/features/ai_chat/application/document_attachment.dart';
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

  test(
    'Summarize saves and reads locally with a separate generic explanation',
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
          AttachmentStatus.saving,
          AttachmentStatus.summarizing,
        ]),
      );
      expect(fake.summaries, isEmpty);
      expect(fake.topics.single.topic, CareGuideTopic.hba1c);
      expect(await _uploads(), before + 1);
      // The card is done; the summary is in the conversation.
      expect(c.read(documentAttachmentProvider), isNull);
      final messages = c.read(careNavigatorProvider).messages;
      expect(messages.any((message) => message.isDocument), isTrue);
      expect(messages.last.kind, ChatKind.live);
      expect(
        messages.firstWhere((m) => m.kind == ChatKind.summary).text,
        contains('7.9 %'),
      );
      expect(c.read(careNavigatorProvider).report, isNotNull);
    },
  );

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

  test(
    'a PDF without an approved concept is read entirely on device',
    () async {
      final fake = FakeReportAiClient();
      final c = await _patient(client: fake);
      final attachment = c.read(documentAttachmentProvider.notifier);
      final pdf = await _pdf([
        'Library opening hours',
        'Visitors return their books at reception.',
      ]);

      await attachment.attach(
        'library-announcement.PDF',
        Uint8List.fromList([0xef, 0xbb, 0xbf, ...pdf]),
      );
      expect(c.read(documentAttachmentProvider)!.canSummarize, isTrue);
      expect(fake.summaries, isEmpty);
      await attachment.send();

      expect(fake.summaries, isEmpty);
      expect(fake.topics, isEmpty);
      expect(
        c.read(careNavigatorProvider).messages.last.kind,
        ChatKind.summary,
      );
      expect(
        c.read(careNavigatorProvider).messages.last.text,
        contains('Visitors return their books at reception.'),
      );
      expect(c.read(documentAttachmentProvider), isNull);
      expect(c.read(careNavigatorProvider).report, isNotNull);
    },
  );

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

  test(
    'a failed generic explanation can be retried without saving again',
    () async {
      final fake = FakeReportAiClient()
        ..failNext = const ReportAiException(ReportAiFailureKind.timeout);
      final c = await _patient(client: fake);
      final attachment = c.read(documentAttachmentProvider.notifier);
      final before = await _uploads();
      await attachment.attach('panel.txt', _txtBytes);
      await attachment.send();
      await _settle();
      final failed = c.read(careNavigatorProvider).messages.last;
      expect(failed.kind, ChatKind.error);
      expect(failed.retryTopic, CareGuideTopic.hba1c);
      await c
          .read(careNavigatorProvider.notifier)
          .retry(
            failed.retryQuestion!,
            topic: failed.retryTopic,
            document: true,
          );
      await _settle();
      expect(fake.topics, hasLength(2));
      expect(fake.summaries, isEmpty);
      expect(await _uploads(), before + 1, reason: 'one record, not two');
      expect(c.read(documentAttachmentProvider), isNull);
    },
  );

  test('double tap on Summarize sends once', () async {
    final fake = FakeReportAiClient()..hold = Completer();
    final c = await _patient(client: fake);
    final attachment = c.read(documentAttachmentProvider.notifier);
    final before = await _uploads();
    await attachment.attach('panel.txt', _txtBytes);
    unawaited(attachment.send());
    unawaited(attachment.send());
    await _settle();
    fake.hold!.complete();
    await _settle();
    expect(fake.topics, hasLength(1));
    expect(fake.summaries, isEmpty);
    expect(await _uploads(), before + 1);
  });

  test('removing during the generic request discards the late reply', () async {
    final fake = FakeReportAiClient()..hold = Completer();
    final c = await _patient(client: fake);
    final attachment = c.read(documentAttachmentProvider.notifier);
    await attachment.attach('panel.txt', _txtBytes);
    unawaited(attachment.send());
    await _settle();
    expect(c.read(documentAttachmentProvider)!.busy, isTrue);
    attachment.remove();
    fake.hold!.complete();
    await _settle();
    expect(c.read(documentAttachmentProvider), isNull);
    expect(c.read(careNavigatorProvider).messages, hasLength(1));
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
    'without the AI service: summarized on the device, labelled, nothing uploaded',
    () async {
      final c = await _patient();
      final attachment = c.read(documentAttachmentProvider.notifier);
      await attachment.attach('panel.txt', _txtBytes);
      await attachment.send();
      await _settle();
      final replies = c.read(careNavigatorProvider).messages;
      final summary = replies.firstWhere((m) => m.kind == ChatKind.summary);
      expect(summary.text, contains('7.9 %'));
      expect(summary.processing, contains('locally'));
      expect(replies.last.kind, ChatKind.unavailable);
    },
  );

  test(
    'a partial summary explains its limits without sending long text',
    () async {
      final fake = FakeReportAiClient()
        ..summary = const DocumentSummary(
          overview: 'A long synthetic report.',
          points: ['The document lists sodium 139 mmol/L.'],
          coverage: SummaryCoverage(
            sourceChars: 200000,
            processedChars: 120000,
            complete: false,
          ),
        );
      final c = await _patient(client: fake);
      final attachment = c.read(documentAttachmentProvider.notifier);
      final long =
          'Sodium 139 mmol/L. Routine notes without measurements.\n' * 4000;
      await attachment.attach(
        'long.txt',
        Uint8List.fromList(utf8.encode(long)),
      );
      expect(c.read(documentAttachmentProvider)!.extractionComplete, isFalse);
      await attachment.send();
      await _settle();
      expect(fake.summaries, isEmpty);
      expect(fake.topics, isEmpty);
      expect(
        c.read(careNavigatorProvider).messages.last.note,
        contains('only part'),
      );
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
                    data: request.path == '/v1/assistant/document/summarize'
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
            requests.length >= 2 &&
            find
                .byKey(const ValueKey('assistant-attachment'))
                .evaluate()
                .isEmpty,
      );
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 80));
      }
      // MyHealth AI summarizes the document from its text with identifiers
      // removed (the CPR here); the original file is never sent. Then the
      // generic HbA1c definition is asked for by topic only.
      expect(requests.map((r) => r.path), [
        '/v1/assistant/document/summarize',
        '/v1/care-guide',
      ]);
      final summarized = jsonEncode(requests.first.body);
      expect(summarized, isNot(contains('998877')));
      expect(summarized, contains('HbA1c 7.9 % High'));
      expect(requests.last.body, {'topic': 'hba1c', 'lang': locale});
      final formattedReply = find.byWidgetPredicate(
        (widget) =>
            widget is SelectableText &&
            widget.textSpan?.toPlainText().contains('A laboratory report.') ==
                true,
      );
      final reply = tester.widget<SelectableText>(formattedReply);
      final headings = reply.textSpan!.children!
          .whereType<TextSpan>()
          .where((span) => span.style?.fontWeight == FontWeight.w700)
          .map((span) => span.text!.trim());
      expect(
        headings,
        locale == 'ar'
            ? ['ماذا يقول مستندك؟', 'معلومات مهمة']
            : ['What does your document say?', 'Important information'],
      );
      expect(
        reply.textDirection,
        locale == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      );
      final evidence = find.byType(ExpansionTile);
      final quote = find.text('HbA1c 7.9 % High');
      expect(quote, findsNothing);
      final evidenceButton = find.descendant(
        of: evidence,
        matching: find.byType(ListTile),
      );
      await Scrollable.ensureVisible(
        tester.element(evidenceButton),
        alignment: .5,
      );
      await tester.pump();
      await tester.tap(evidenceButton);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(quote, findsOneWidget);
      expect(find.byKey(const ValueKey('assistant-attachment')), findsNothing);
      expect(
        find.textContaining(
          locale == 'ar'
              ? 'المستند: synthetic-report'
              : 'Document: synthetic-report',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.enterText(
        find.byKey(const ValueKey('assistant-input')),
        'My CPR is TEST-CPR-998877. How do I book an appointment?',
      );
      await tester.tap(find.byKey(const ValueKey('assistant-send')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(requests, hasLength(3));
      // An app question goes to MyHealth AI: the typed CPR is redacted, and
      // nothing from the attached document (or the question asked about
      // it) is sent — only that a document is attached.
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
