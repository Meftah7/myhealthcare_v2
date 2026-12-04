/// MyHealth navigation and report summaries. The assistant sends only an
/// allowlisted generic topic and a language to the gateway.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/di.dart';
import '../../../core/utils/format.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/enums.dart';
import '../../../services/ai/report_ai_client.dart';
import '../../auth/application/session.dart';
import '../../care/application/care_providers.dart';
import '../../notifications/application/notification_providers.dart';
import '../../patient/application/patient_data_providers.dart';
import 'assistant_actions.dart';
import 'assistant_connection.dart';
import 'assistant_knowledge.dart';
import 'assistant_policy.dart';
import 'assistant_privacy.dart';
import 'care_guide_policy.dart';
import 'document_attachment.dart';
import 'document_verifier.dart';
import 'report_reader.dart';

enum ChatRole { user, model }

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}

/// What produced a model message — shown as a label in the chat.
enum ChatKind {
  /// A fixed reply or the on-device guide.
  guide,

  /// Made on this device from the document's text (not AI).
  summary,

  /// A reply from the MyHealth AI service.
  live,
  cached,

  /// The capability is not connected in this build.
  unavailable,

  /// A live request failed; [ChatMessage.retryQuestion] can be retried.
  error,
}

/// Parts of a document summary as shown in the chat.
class ReportSummaryContent {
  const ReportSummaryContent({
    required this.overview,
    required this.findings,
    this.scanNotes = const [],
  });

  final List<String> overview;
  final List<String> findings;
  final List<String> scanNotes;

  String get text => [
    ...overview,
    for (final point in findings) '• $point',
    ...scanNotes,
  ].join('\n');
}

class ChatMessage {
  const ChatMessage(
    this.role,
    this.text, {
    this.isEmergency = false,
    this.kind = ChatKind.guide,
    this.quotes = const [],
    this.documentExplanation,
    this.reportSummary,
    this.supported,
    this.note,
    this.processing,
    this.retryQuestion,
    this.retryTopic,
    this.retryDocument = false,
    this.isGreeting = false,
    this.actions = const [],
    this.arabic = false,
    this.isMedicalRefusal = false,
    this.isDocument = false,
    this.targets = const [],
    this.isPrivate = false,
    this.isFixedReply = false,
  });

  final ChatRole role;
  final String text;
  final bool isEmergency;
  final ChatKind kind;

  /// Excerpts verified on the server to appear verbatim in the document.
  final List<String> quotes;
  final DocumentExplanation? documentExplanation;
  final ReportSummaryContent? reportSummary;

  /// For document lookups: false when the document does not say.
  final bool? supported;

  /// Coverage / mode disclosure shown under the message.
  final String? note;
  final String? processing;

  /// For [ChatKind.error]: the message to send again (also offered back to
  /// the input so the draft is never lost).
  final String? retryQuestion;
  final CareGuideTopic? retryTopic;
  final bool retryDocument;

  /// The opening welcome, shown from the app's translations.
  final bool isGreeting;

  /// Buttons under the message. Shown only when the signed-in patient may
  /// open the destination; nothing happens until they tap.
  final List<AssistantAction> actions;

  /// The message is in Arabic: its button labels are too.
  final bool arabic;

  /// The fixed reply to a medical question.
  final bool isMedicalRefusal;

  /// The patient's "summarize this document" turn (not a chat question).
  final bool isDocument;

  /// MyHealth AI's navigation buttons, from the app's own registry and
  /// already checked for the signed-in person (checked again on tap).
  final List<AssistantTarget> targets;

  /// Stays on this device: never sent to the AI service as conversation
  /// history (answers about the person's own data, and questions asked
  /// while a document is attached).
  final bool isPrivate;

  /// A pre-written reply from MyHealth AI (out of scope, security, a
  /// greeting…), shown without a source label: the same text comes from
  /// the gateway's own checks or after the AI classified the request.
  final bool isFixedReply;
}

const _greeting = ChatMessage(
  ChatRole.model,
  'Hi! Ask me how to find something in the app, or attach a document '
  '(PDF, Word or text) to get a short summary.',
  isGreeting: true,
);

ChatMessage _emergencyReply(bool arabic) => ChatMessage(
  ChatRole.model,
  AssistantText.emergency(arabic),
  isEmergency: true,
  arabic: arabic,
);

/// The document a conversation is about. [text] stays in memory only for
/// the life of the conversation (never persisted or logged).
class ReportContext {
  const ReportContext({
    required this.id,
    required this.title,
    required this.text,
    required this.extractionPartial,
    this.stored = false,
    this.originalPdf,
    this.unreadablePages = const [],
    this.scannedText = const {},
    this.ocrAvailable = false,
    this.verified,
  });

  final String id;
  final String title;
  final String text;

  /// The on-device extraction hit its cap, so the text itself is incomplete.
  final bool extractionPartial;
  final bool stored;
  final Uint8List? originalPdf;
  final List<int> unreadablePages;
  final Map<int, String> scannedText;
  final bool ocrAvailable;

  /// A document MyHealth issued, verified on this device: explained from its
  /// record ([text] is empty — the file's text is never used).
  final RecordFacts? verified;

  String get conceptText => [text, ...scannedText.values].join('\n');
}

class CareNavigatorState {
  const CareNavigatorState({
    required this.messages,
    this.sending = false,
    this.reportContext,
  });
  final List<ChatMessage> messages;

  /// A chat message is on its way (attachments have their own state).
  final bool sending;

  /// The document under discussion, or null.
  final ReportContext? reportContext;

  ({String id, String title})? get report => reportContext == null
      ? null
      : (id: reportContext!.id, title: reportContext!.title);

  CareNavigatorState copyWith({List<ChatMessage>? messages, bool? sending}) =>
      CareNavigatorState(
        messages: messages ?? this.messages,
        sending: sending ?? this.sending,
        reportContext: reportContext,
      );
}

/// Whether the live AI service answered its readiness check.
final careNavigatorLiveProvider = FutureProvider<bool>(
  (ref) async =>
      await ref.watch(assistantConnectionProvider.future) ==
      GatewayReadiness.available,
);

class CareNavigator extends Notifier<CareNavigatorState> {
  int _generation = 0;
  CancelToken? _cancel;
  ({CareGuideTopic? topic, ChatKind kind, bool document})? _processing;

  @override
  CareNavigatorState build() {
    // A new account (sign-out, switch, linked-account change) starts a fresh
    // conversation: no document text or replies carry over between patients.
    ref.watch(currentUserProvider.select((u) => u?.id));
    _invalidate();
    ref.onDispose(_invalidate);
    return const CareNavigatorState(messages: [_greeting]);
  }

  /// The last document answer was made by MyHealth AI from the document's
  /// text with identifiers removed (for "How this answer was made").
  bool _documentSentRedacted = false;

  void _invalidate() {
    _generation++;
    _processing = null;
    _documentSentRedacted = false;
    _cancel?.cancel();
    _cancel = null;
  }

  void _log({required bool live}) => unawaited(
    ref
        .read(aiUsageRepositoryProvider)
        .log(
          feature: AiFeature.careNavigator,
          usedLiveModel: live,
          userId: ref.read(currentUserProvider)?.id,
        ),
  );

  void _append(ChatMessage message) =>
      state = state.copyWith(messages: [...state.messages, message]);

  /// The patient's earlier turns, for follow-up detection.
  List<PolicyTurn> _policyHistory() => [
    for (final m in state.messages)
      if (!m.isGreeting && !m.isDocument)
        (fromPatient: m.role == ChatRole.user, text: m.text),
  ];

  /// Sends [raw]. Returns false (and changes nothing) when it is empty or a
  /// message is already on its way — so the input keeps the draft.
  bool send(String raw) {
    final text = raw.trim();
    if (text.isEmpty || state.sending) return false;
    final history = _policyHistory();
    state = state.copyWith(
      messages: [
        ...state.messages,
        // Asked about an attached document: kept on this device.
        ChatMessage(
          ChatRole.user,
          text,
          isPrivate: state.reportContext != null,
        ),
      ],
    );
    unawaited(_handle(text, history));
    return true;
  }

  Future<void> _handle(String text, List<PolicyTurn> history) async {
    final report = state.reportContext;
    final arabic =
        isArabicText(text) ||
        (_appInArabic() && !RegExp(r'[a-zA-Z]{4}').hasMatch(text));
    if (isEmergencyStatement(text)) {
      _append(_emergencyReply(arabic));
      return;
    }
    if (asksAboutGuidePrivacy(text)) {
      _append(ChatMessage(ChatRole.model, _disclosure(arabic), arabic: arabic));
      return;
    }
    // Staff and administrators: open conversation about their workspace.
    final user = ref.read(currentUserProvider);
    if (user != null && !user.isPatient) {
      await _handleWorkspace(text, arabic: arabic);
      return;
    }
    // A verified MyHealth document: questions about it go to MyHealth AI with
    // the record's facts (the gateway refuses diagnosis and treatment
    // itself). Questions about using the app keep their usual path.
    if (report?.verified != null &&
        (appGuideTopic(text) == null || isSummaryRequest(text)) &&
        !isSmallTalk(text)) {
      if (isSummaryRequest(text)) {
        await _explainVerified(report!, arabic: arabic);
      } else {
        await _followupVerified(report!, text, arabic: arabic);
      }
      return;
    }
    final topic = appGuideTopic(text);
    if (topic != null && isDirectGuideAction(text)) {
      final action = _actionForTopic(topic)!;
      _append(
        ChatMessage(
          ChatRole.model,
          AssistantText.navigation(action, arabic),
          arabic: arabic,
          actions: [action],
        ),
      );
      return;
    }
    final concept = reportGuideTopic(text);
    if (report != null &&
        concept != null &&
        asksForTestDefinition(text) &&
        reportGuideTopicFor(text: report.conceptText, topic: concept)) {
      if (report.stored && !await _stillAuthorized(report.id)) return;
      if (!identical(state.reportContext, report)) return;
      await _requestGuide(concept, text, arabic: arabic, document: true);
      return;
    }
    if (isMedicalQuestion(
          text,
          history: history,
          hasDocument: report != null,
        ) &&
        (!isSummaryRequest(text) || mentionsUrgency(text))) {
      await _refuseMedical(arabic, question: text);
      return;
    }
    // "When is my next appointment?" — answered here from the app's own
    // data; nothing about it is sent to the AI service.
    if (report == null && await _answerPersonal(text, arabic: arabic)) return;
    if (topic != null && !isSummaryRequest(text)) {
      if (await _converse(text, arabic: arabic)) return;
      await _requestGuide(topic, text, arabic: arabic);
      return;
    }
    if (report == null && isSummaryRequest(text)) {
      _append(
        ChatMessage(
          ChatRole.model,
          AssistantText.noReport(arabic),
          arabic: arabic,
          actions: const [AssistantAction.uploadReport],
        ),
      );
      return;
    }
    // Without a document, MyHealth AI holds the conversation (follow-ups,
    // "it", "there"). The keyword guide below answers when it is not
    // available.
    if (report == null && await _converse(text, arabic: arabic)) return;
    final actions = navigationRequests(text, aboutReport: report != null);
    if (actions.isNotEmpty) {
      _append(
        ChatMessage(
          ChatRole.model,
          actions.map((a) => AssistantText.navigation(a, arabic)).join('\n'),
          arabic: arabic,
          actions: actions,
        ),
      );
      _log(live: false);
      return;
    }
    if (report != null && !isSmallTalk(text)) {
      if (report.stored && !await _stillAuthorized(report.id)) return;
      if (!identical(state.reportContext, report)) return;
      if (isSummaryRequest(text)) {
        await _summarize(report, text, arabic: arabic);
      } else {
        if (await _askDocumentWithAi(report, text, arabic: arabic)) return;
        _processing = (topic: null, kind: ChatKind.summary, document: true);
        _append(_answerOnDevice(report, text));
      }
      return;
    }
    _append(
      ChatMessage(
        ChatRole.model,
        AssistantText.fallback(arabic),
        arabic: arabic,
        note: offlineReason(ref.read(assistantReadinessProvider), arabic),
      ),
    );
    _log(live: false);
  }

  // --- Verified MyHealth documents ---------------------------------------------

  /// A document the app verified (document_verifier.dart): explained from
  /// MyHealth's own record, in the document's language.
  Future<void> showVerifiedDocument({
    required String id,
    required String title,
    required RecordFacts facts,
    Uint8List? originalPdf,
  }) async {
    _invalidate();
    _processing = null;
    final report = ReportContext(
      id: id,
      title: title,
      text: '',
      extractionPartial: false,
      originalPdf: originalPdf,
      verified: facts,
    );
    state = CareNavigatorState(
      reportContext: report,
      messages: [
        if (state.reportContext == null) ...state.messages else _greeting,
        ChatMessage(
          ChatRole.user,
          '📎 $title',
          isDocument: true,
          arabic: facts.arabic,
        ),
      ],
    );
    await _explainVerified(report);
  }

  /// MyHealth's reply to a file it did not issue, or may not open here.
  void showUnverifiedDocument({
    required String title,
    required DocumentCheck check,
  }) {
    _invalidate();
    final arabic = _appInArabic();
    state = CareNavigatorState(
      messages: [
        if (state.reportContext == null) ...state.messages else _greeting,
        ChatMessage(ChatRole.user, '📎 $title', isPrivate: true),
        ChatMessage(
          ChatRole.model,
          arabic
              ? 'عذرًا، يمكنني تحليل المستندات الرسمية الصادرة عن ماي هيلث فقط. يرجى اختيار مستند موثّق من حسابك في ماي هيلث.'
              : "I'm sorry, but I can only analyze official documents issued by MyHealth. Please select a verified document from your MyHealth account.",
          arabic: arabic,
          isFixedReply: true,
          isPrivate: true,
          note: switch (check) {
            DocumentCheck.notAuthorized =>
              arabic
                  ? 'هذا المستند غير مرتبط بحسابك في ماي هيلث.'
                  : 'This document is not linked to your MyHealth account.',
            DocumentCheck.superseded =>
              arabic
                  ? 'صدرت نسخة أحدث من هذا المستند.'
                  : 'A newer version of this document has been issued.',
            DocumentCheck.revoked =>
              arabic
                  ? 'سحبت العيادة هذا المستند.'
                  : 'The clinic has withdrawn this document.',
            DocumentCheck.external =>
              arabic
                  ? 'هذا الملف لم يصدر عن ماي هيلث.'
                  : 'This file was not issued by MyHealth.',
            _ => null,
          },
          actions: const [AssistantAction.openSickLeave],
        ),
      ],
    );
  }

  RecordDocumentClient? get _recordClient {
    final client = ref.read(reportAiClientProvider);
    return client is RecordDocumentClient && client.isConfigured
        ? client as RecordDocumentClient
        : null;
  }

  Future<void> _explainVerified(
    ReportContext report, {
    bool? arabic,
    bool simple = false,
  }) {
    final facts = report.verified!;
    final ar = arabic ?? facts.arabic;
    return _verifiedTurn(
      report,
      arabic: ar,
      explanation: true,
      retryQuestion: ar ? 'لخص المستند' : 'Summarize this document',
      call: (client, cancel) => client.explainRecord(
        facts,
        arabic: arabic,
        simple: simple,
        cancelToken: cancel,
      ),
    );
  }

  Future<void> _followupVerified(
    ReportContext report,
    String text, {
    required bool arabic,
  }) => _verifiedTurn(
    report,
    arabic: arabic,
    retryQuestion: text,
    call: (client, cancel) => client.followupRecord(
      report.verified!,
      question: redactPersonalText(text),
      history: _documentHistory(),
      arabic: arabic,
      cancelToken: cancel,
    ),
  );

  Future<void> _verifiedTurn(
    ReportContext report, {
    required Future<DocumentExplanation> Function(
      RecordDocumentClient client,
      CancelToken cancel,
    )
    call,
    required bool arabic,
    required String retryQuestion,
    bool explanation = false,
  }) async {
    final client = _recordClient;
    if (client == null) {
      _append(
        ChatMessage(
          ChatRole.model,
          _verifiedUnavailable(arabic),
          kind: ChatKind.unavailable,
          arabic: arabic,
          retryQuestion: retryQuestion,
        ),
      );
      return;
    }
    final generation = _generation;
    final cancel = CancelToken();
    _cancel = cancel;
    state = state.copyWith(sending: true);
    try {
      final knowledge = await _knowledge();
      final reply = await call(client, cancel);
      if (generation != _generation ||
          !identical(state.reportContext, report)) {
        return;
      }
      final kind = reply.live ? ChatKind.live : ChatKind.guide;
      _processing = (topic: null, kind: kind, document: true);
      _append(
        ChatMessage(
          ChatRole.model,
          reply.text,
          documentExplanation: reply,
          quotes: reply.quotes,
          kind: kind,
          arabic: reply.arabic,
          // The app's emergency colour: emergencies, and a document that
          // records an urgent finding.
          isEmergency: reply.emergency || (explanation && reply.urgent),
          isMedicalRefusal: reply.refusal,
          // MyHealth's fixed wording carries no source label, as in the app.
          isFixedReply: !reply.live,
          isPrivate: true,
          targets: _offerable(knowledge, reply.targets),
          note: reply.disclaimer,
          processing: reply.refusal || reply.emergency
              ? null
              : _verifiedDisclosure(reply.arabic),
        ),
      );
      _log(live: reply.live);
    } on ReportAiException catch (error) {
      if (generation != _generation ||
          error.kind == ReportAiFailureKind.cancelled) {
        return;
      }
      ref.read(assistantConnectionProvider.notifier).reportFailure(error.kind);
      _append(
        ChatMessage(
          ChatRole.model,
          _verifiedUnavailable(arabic),
          kind: ChatKind.error,
          arabic: arabic,
          retryQuestion: retryQuestion,
        ),
      );
    } finally {
      if (generation == _generation) state = state.copyWith(sending: false);
      if (identical(_cancel, cancel)) _cancel = null;
    }
  }

  static String _verifiedUnavailable(bool arabic) => arabic
      ? 'مساعد ماي هيلث الذكي غير متاح الآن، لذلك لا يمكنني شرح هذا المستند. حاول بعد قليل.'
      : "MyHealth AI isn't available right now, so I can't explain this document. Try again in a moment.";

  static String _verifiedDisclosure(bool arabic) => arabic
      ? 'تحقق ماي هيلث من أن هذا الملف بالضبط صادر عنه وأن حسابك يملك صلاحية فتحه، ثم شرح سجل ماي هيلث نفسه — لا نصًا مقروءًا من الملف. أُرسلت حقائق السجل فقط إلى مساعد ماي هيلث الذكي (دون اسم أو معرّف أو رمز تحقق أو اسم الطبيب). تأتي الحالة الصحية مما يسجله المستند، لا من الذكاء الاصطناعي.'
      : "MyHealth checked that this exact file is one it issued and that your account may open it, then explained MyHealth's own record of it — not text read from the file. Only the record's facts were sent to MyHealth AI (no name, ID, verification code or clinician). The health status comes from what the document records, not from the AI.";

  // --- MyHealth AI ---------------------------------------------------------

  Future<AssistantKnowledge?> _knowledge() async {
    try {
      return await ref.read(assistantKnowledgeProvider.future);
    } on Object {
      return null;
    }
  }

  /// The targets among [ids] the signed-in person may be offered.
  List<AssistantTarget> _offerable(
    AssistantKnowledge? knowledge,
    Iterable<String> ids,
  ) => [
    if (knowledge != null)
      for (final id in {...ids})
        if (knowledge[id] case final t? when canOfferAssistantTargetNow(ref, t))
          t,
  ].take(AssistantLimits.maxTargets).toList();

  /// Earlier turns for context: identifiers removed, and nothing that came
  /// from a document, the person's own data, a failure or the greeting.
  List<AssistantTurn> _conversationHistory(AssistantKnowledge? knowledge) {
    final earlier = state.messages.isEmpty
        ? const <ChatMessage>[]
        : state.messages.sublist(0, state.messages.length - 1);
    final turns = <AssistantTurn>[
      for (final m in earlier)
        if (!m.isGreeting &&
            !m.isDocument &&
            !m.isPrivate &&
            m.kind != ChatKind.summary &&
            m.kind != ChatKind.error &&
            m.kind != ChatKind.unavailable &&
            m.quotes.isEmpty &&
            m.supported == null &&
            m.processing == null)
          (
            fromUser: m.role == ChatRole.user,
            text: redactPersonalText(m.text),
            targets: m.role == ChatRole.user
                ? const <String>[]
                : [
                    for (final id in {
                      ...m.targets.map((t) => t.id),
                      ...m.actions.map((a) => a.id),
                    })
                      if (knowledge?[id] != null) id,
                  ].take(AssistantLimits.maxTargets).toList(),
          ),
    ];
    return turns.length > AssistantLimits.maxHistoryTurns
        ? turns.sublist(turns.length - AssistantLimits.maxHistoryTurns)
        : turns;
  }

  /// One turn of open conversation with MyHealth AI. Returns false (having
  /// changed nothing) when the service cannot answer here, so the on-device
  /// guide replies instead.
  Future<bool> _converse(String text, {required bool arabic}) async {
    final client = ref.read(reportAiClientProvider);
    final user = ref.read(currentUserProvider);
    if (client is! InAppAssistantClient || !client.isConfigured) return false;
    if (user == null) return false;
    final generation = _generation;
    final cancel = CancelToken();
    _cancel = cancel;
    state = state.copyWith(sending: true);
    try {
      final knowledge = await _knowledge();
      if (generation != _generation) return true;
      final AssistantReply reply;
      try {
        reply = await (client as InAppAssistantClient).converse(
          message: redactPersonalText(text),
          history: _conversationHistory(knowledge),
          role: assistantRoleName(user.role),
          staffRole: ref.read(assistantStaffRoleProvider)?.name,
          arabic: arabic,
          hasDocument: state.reportContext != null,
          cancelToken: cancel,
        );
      } on ReportAiException catch (error) {
        if (generation != _generation ||
            error.kind == ReportAiFailureKind.cancelled) {
          return true;
        }
        ref
            .read(assistantConnectionProvider.notifier)
            .reportFailure(error.kind);
        // Not usable here at all: the on-device guide answers instead.
        if (const {
          ReportAiFailureKind.unavailable,
          ReportAiFailureKind.providerUnavailable,
          ReportAiFailureKind.unauthorized,
          ReportAiFailureKind.network,
        }.contains(error.kind)) {
          return false;
        }
        _append(
          ChatMessage(
            ChatRole.model,
            // Say why, so "try again" vs "wait a minute" is clear.
            arabic
                ? switch (error.kind) {
                    ReportAiFailureKind.rateLimited =>
                      'طلبات كثيرة في وقت قصير. انتظر دقيقة ثم حاول مرة أخرى.',
                    ReportAiFailureKind.timeout =>
                      'استغرق مساعد ماي هيلث الذكي وقتًا طويلًا للرد. حاول مرة أخرى.',
                    ReportAiFailureKind.rejected =>
                      'تعذر إرسال هذه الرسالة (قد تكون طويلة جدًا).',
                    _ =>
                      'لم يتمكن مساعد ماي هيلث الذكي من الرد الآن. حاول مرة أخرى.',
                  }
                : reportAiFailureMessage(error.kind),
            kind: ChatKind.error,
            arabic: arabic,
            retryQuestion: text,
          ),
        );
        return true;
      }
      if (generation != _generation) return true;
      final kind = switch (reply.source) {
        AssistantSource.deepseek => ChatKind.live,
        AssistantSource.cache => ChatKind.cached,
        AssistantSource.local => ChatKind.guide,
      };
      _processing = (topic: null, kind: kind, document: false);
      _append(
        ChatMessage(
          ChatRole.model,
          reply.message,
          kind: kind,
          arabic: isArabicText(reply.message),
          isEmergency: reply.emergency,
          isMedicalRefusal: reply.medical,
          isFixedReply: reply.fixed,
          note: reply.note,
          targets: _offerable(knowledge, reply.targets),
        ),
      );
      _log(live: reply.source == AssistantSource.deepseek);
      return true;
    } finally {
      if (generation == _generation) state = state.copyWith(sending: false);
      if (identical(_cancel, cancel)) _cancel = null;
    }
  }

  /// Staff and administrators: MyHealth AI, or — when it is not available —
  /// the pages of theirs that the message names.
  Future<void> _handleWorkspace(String text, {required bool arabic}) async {
    if (await _converse(text, arabic: arabic)) return;
    final knowledge = await _knowledge();
    final lower = text.toLowerCase();
    final named = <String>[
      if (knowledge != null)
        for (final t in knowledge.targets.values)
          for (final label in [t.labelEn, t.labelAr])
            if (label.replaceFirst(RegExp(r'^(Open|فتح)\s+'), '').toLowerCase()
                case final name when name.length > 3 && lower.contains(name))
              t.id,
    ];
    final targets = _offerable(knowledge, named);
    _append(
      ChatMessage(
        ChatRole.model,
        AssistantText.workspaceOffline(arabic, matched: targets.isNotEmpty),
        arabic: arabic,
        targets: targets,
        note: offlineReason(ref.read(assistantReadinessProvider), arabic),
      ),
    );
    _log(live: false);
  }

  /// The document client, when this build has one.
  DocumentAssistantClient? get _documentClient {
    final client = ref.read(reportAiClientProvider);
    return client is DocumentAssistantClient && client.isConfigured
        ? client as DocumentAssistantClient
        : null;
  }

  /// The document's readable text, identifiers removed — all MyHealth AI
  /// ever receives of it.
  String _redactedDocument(ReportContext report) => redactDocumentText(
    report.conceptText,
    names: [?ref.read(currentUserProvider)?.fullName],
  ).trim();

  /// The earlier turns of this document conversation, identifiers removed.
  List<ReportTurn> _documentHistory() {
    final messages = state.messages;
    final start = messages.lastIndexWhere((m) => m.isDocument) + 1;
    final turns = <ReportTurn>[
      for (final m in messages.sublist(start, messages.length - 1))
        if (m.kind != ChatKind.error &&
            m.kind != ChatKind.unavailable &&
            !m.isGreeting &&
            m.text.trim().isNotEmpty)
          ReportTurn(
            fromPatient: m.role == ChatRole.user,
            text: redactPersonalText(m.text),
          ),
    ];
    return turns.length > ReportAiLimits.maxHistoryTurns
        ? turns.sublist(turns.length - ReportAiLimits.maxHistoryTurns)
        : turns;
  }

  /// MyHealth AI's summary of the attached document. False (nothing
  /// changed) when it cannot be made here, so the on-device summary runs.
  Future<bool> _summarizeWithAi(
    ReportContext report, {
    required bool arabic,
  }) async {
    final client = _documentClient;
    final text = _redactedDocument(report);
    if (client == null || text.isEmpty) return false;
    final generation = _generation;
    final cancel = CancelToken();
    _cancel = cancel;
    state = state.copyWith(sending: true);
    try {
      final summary = await client.summarizeRedacted(
        text: text,
        arabic: arabic,
        sourceChars: text.length,
        extractionComplete: !report.extractionPartial,
        idempotencyKey:
            'summary${DateTime.now().microsecondsSinceEpoch}$generation',
        cancelToken: cancel,
      );
      if (generation != _generation) return true;
      if (!summary.readable) return false;
      _documentSentRedacted = true;
      _processing = (topic: null, kind: ChatKind.live, document: true);
      final content = ReportSummaryContent(
        overview: [summary.overview],
        findings: summary.points,
      );
      _append(
        ChatMessage(
          ChatRole.model,
          content.text,
          reportSummary: content,
          kind: ChatKind.live,
          arabic: arabic,
          quotes: summary.quotes,
          note: summary.coverage.complete
              ? null
              : AssistantText.partial(arabic),
          processing: _disclosure(arabic),
        ),
      );
      _log(live: true);
      return true;
    } on ReportAiException catch (error) {
      if (generation != _generation ||
          error.kind == ReportAiFailureKind.cancelled) {
        return true;
      }
      ref.read(assistantConnectionProvider.notifier).reportFailure(error.kind);
      return false;
    } finally {
      if (generation == _generation) state = state.copyWith(sending: false);
      if (identical(_cancel, cancel)) _cancel = null;
    }
  }

  /// MyHealth AI's answer about what the attached document says. False
  /// (nothing changed) when it cannot answer here, so the on-device lookup
  /// runs.
  Future<bool> _askDocumentWithAi(
    ReportContext report,
    String question, {
    required bool arabic,
  }) async {
    final client = _documentClient;
    final text = _redactedDocument(report);
    if (client == null || text.isEmpty) return false;
    final generation = _generation;
    final cancel = CancelToken();
    _cancel = cancel;
    state = state.copyWith(sending: true);
    try {
      final answer = await client.askRedacted(
        text: text,
        question: redactPersonalText(question),
        history: _documentHistory(),
        cancelToken: cancel,
      );
      if (generation != _generation) return true;
      _documentSentRedacted = !answer.refusal;
      final kind = answer.refusal ? ChatKind.guide : ChatKind.live;
      _processing = (topic: null, kind: kind, document: true);
      _append(
        ChatMessage(
          ChatRole.model,
          answer.answer,
          kind: kind,
          arabic: isArabicText(answer.answer),
          quotes: answer.quotes,
          supported: answer.supported,
          isMedicalRefusal: answer.refusal,
          note: answer.note,
          actions: [
            for (final id in {?answer.action, ...answer.actions})
              ?AssistantAction.fromId(id),
          ],
          processing: answer.refusal ? null : _disclosure(arabic),
        ),
      );
      _log(live: !answer.refusal);
      return true;
    } on ReportAiException catch (error) {
      if (generation != _generation ||
          error.kind == ReportAiFailureKind.cancelled) {
        return true;
      }
      ref.read(assistantConnectionProvider.notifier).reportFailure(error.kind);
      return false;
    } finally {
      if (generation == _generation) state = state.copyWith(sending: false);
      if (identical(_cancel, cancel)) _cancel = null;
    }
  }

  /// Answers a question about the patient's own data from the app, with
  /// the page to check. Returns false when [text] is not such a question.
  Future<bool> _answerPersonal(String text, {required bool arabic}) async {
    final question = personalQuestion(text);
    if (question == null) return false;
    final generation = _generation;
    final knowledge = await _knowledge();
    String reply;
    List<String> ids;
    try {
      switch (question) {
        case PersonalQuestion.nextAppointment:
          final next = await ref.read(nextAppointmentProvider.future);
          reply = AssistantText.nextAppointment(
            arabic,
            next == null ? null : fmtDateTime(next.slotStart),
          );
          ids = [
            if (next == null)
              'book_appointment'
            else
              'open_appointment_history',
          ];
        case PersonalQuestion.unreadMessages:
          final threads = await ref.read(patientThreadsProvider.future);
          reply = AssistantText.unreadMessages(
            arabic,
            threads.fold<int>(0, (n, t) => n + t.unreadForPatient),
          );
          ids = ['open_messages'];
        case PersonalQuestion.notifications:
          final feed = await ref.read(myNotificationsProvider.future);
          reply = AssistantText.unreadNotifications(
            arabic,
            feed.where((n) => !n.isRead).length,
          );
          ids = ['patient_notifications'];
      }
    } on Object {
      reply = AssistantText.personalUnavailable(arabic);
      ids = switch (question) {
        PersonalQuestion.nextAppointment => ['open_appointment_history'],
        PersonalQuestion.unreadMessages => ['open_messages'],
        PersonalQuestion.notifications => ['patient_notifications'],
      };
    }
    if (generation != _generation) return true;
    _append(
      ChatMessage(
        ChatRole.model,
        reply,
        arabic: arabic,
        targets: _offerable(knowledge, ids),
        isPrivate: true,
      ),
    );
    _log(live: false);
    return true;
  }

  static AssistantAction? _actionForTopic(CareGuideTopic topic) =>
      switch (topic) {
        CareGuideTopic.bookAppointment => AssistantAction.bookAppointment,
        CareGuideTopic.manageAppointment =>
          AssistantAction.openAppointmentHistory,
        CareGuideTopic.viewRecords => AssistantAction.openRecords,
        CareGuideTopic.messageCareTeam => AssistantAction.openMessages,
        CareGuideTopic.viewPayments => AssistantAction.openPayments,
        CareGuideTopic.viewDocuments => AssistantAction.openSickLeave,
        _ => null,
      };

  String _disclosure(bool arabic) {
    // A verified MyHealth document: explained from its record, not the file.
    if (state.reportContext?.verified != null) {
      return _verifiedDisclosure(arabic);
    }
    final record = _processing;
    final topic = record?.topic;
    final label = topic == null ? null : guideTopicLabel(topic, arabic);
    final report = state.reportContext;
    final foundText =
        report != null &&
        (report.text.isNotEmpty || report.scannedText.isNotEmpty);
    final opening = record?.document == true
        ? (foundText
              ? (arabic
                    ? 'قرأ ماي هيلث النص المتاح على جهازك. '
                    : 'MyHealth read the available text on your device. ')
              : (arabic
                    ? 'حاول ماي هيلث قراءة المستند على جهازك. '
                    : 'MyHealth tried to read the document on your device. '))
        : '';
    if (record?.document == true &&
        record?.topic == null &&
        record?.kind == ChatKind.live &&
        _documentSentRedacted) {
      return arabic
          ? 'قرأ ماي هيلث المستند على جهازك، وحذف الأسماء ومعرّفات المريض '
                'والمستند وبيانات الملف الصحي مثل الحالات الصحية والأدوية الحالية، '
                'بالإضافة إلى أرقام الهواتف والبريد الإلكتروني والعناوين وبعض التواريخ. '
                'ثم أرسل النص المتبقي إلى DeepSeek لإعداد هذه الإجابة. لم يُرسل الملف الأصلي. '
                'قد تبقى تفاصيل طبية في النص.'
          : 'MyHealth read the document on your device and removed names, '
                'patient and document IDs, profile details such as conditions '
                'and current medications, phone numbers, emails, addresses '
                'and some dates. It sent the remaining text to DeepSeek to '
                'make this answer. The original file was not sent. Medical '
                'details in the text may remain.';
    }
    final detail = switch (record?.kind) {
      ChatKind.live =>
        arabic
            ? 'تلقى DeepSeek سؤالًا عامًا عن $label فقط.'
            : 'DeepSeek received only a general question about $label.',
      ChatKind.cached =>
        arabic
            ? 'استخدم ماي هيلث شرحًا عامًا محفوظًا عن $label. لم يتصل بـ DeepSeek لهذه الإجابة.'
            : 'MyHealth reused a saved general explanation about $label. It did not contact DeepSeek for this answer.',
      ChatKind.error =>
        arabic
            ? 'حاول ماي هيلث طلب شرح عام عن $label، ولم يتلقَّ إجابة.'
            : 'MyHealth tried to request a general explanation about $label and did not receive an answer.',
      _ =>
        arabic
            ? 'تتم قراءة المستندات محليًا. لا تُرسل الملفات أو النتائج إلى DeepSeek.'
            : 'MyHealth reads documents locally. It does not send files or results to DeepSeek.',
    };
    final privacy =
        record?.document == true &&
            (record?.kind == ChatKind.live || record?.kind == ChatKind.cached)
        ? (arabic
              ? ' بقي ملفك ونتائجك على جهازك.'
              : ' Your file and results stayed on your device.')
        : '';
    return '$opening$detail$privacy';
  }

  /// The fixed reply to a medical question, with "Message my doctor" when
  /// the patient can message a doctor (else the eligibility rule) and "Book
  /// an appointment".
  Future<void> _refuseMedical(bool arabic, {required String question}) async {
    final generation = _generation;
    // The required refusal stays word for word; what can still help goes
    // in the note: what the attached document is (from the summary already
    // in this chat) and, when the person sounds worried, urgent help.
    final about = asksDocumentPurpose(question) ? _documentOverview() : null;
    final extra = [
      if (about != null) AssistantText.documentIs(arabic, about),
      if (mentionsUrgency(question)) AssistantText.urgentHelp(arabic),
    ];
    var canMessage = false;
    try {
      canMessage = (await ref.read(
        messageableDoctorsProvider.future,
      )).isNotEmpty;
    } on Object {
      canMessage = false;
    }
    if (generation != _generation) return;
    _append(
      ChatMessage(
        ChatRole.model,
        AssistantText.medical(arabic),
        arabic: arabic,
        isMedicalRefusal: true,
        note: [
          ...extra,
          if (!canMessage) AssistantText.messagingEligibility(arabic),
        ].join('\n\n').nullIfEmpty,
        actions: [
          if (canMessage) AssistantAction.openMessages,
          AssistantAction.bookAppointment,
        ],
      ),
    );
    _log(live: false);
  }

  /// The first line of the attached document's summary in this chat (what
  /// kind of document it is), or its title.
  String? _documentOverview() {
    final report = state.reportContext;
    if (report == null) return null;
    final messages = state.messages;
    final start = messages.lastIndexWhere((m) => m.isDocument) + 1;
    for (final m in messages.skip(start)) {
      if (m.role == ChatRole.model &&
          m.kind == ChatKind.live &&
          m.processing != null &&
          m.text.trim().isNotEmpty) {
        return m.text.trim().split('\n').first;
      }
    }
    return '“${report.title}”';
  }

  Future<void> _requestGuide(
    CareGuideTopic topic,
    String retryQuestion, {
    required bool arabic,
    bool document = false,
  }) async {
    final generation = _generation;
    final cancel = CancelToken();
    _cancel = cancel;
    state = state.copyWith(sending: true);
    final action = _actionForTopic(topic);
    try {
      final client = ref.read(reportAiClientProvider);
      if (!client.isConfigured && action != null) {
        _append(
          ChatMessage(
            ChatRole.model,
            AssistantText.navigation(action, arabic),
            arabic: arabic,
            actions: [action],
          ),
        );
        _log(live: false);
        return;
      }
      if (client is! CareGuideClient) {
        throw const ReportAiException(ReportAiFailureKind.unavailable);
      }
      final answer = await (client as CareGuideClient).explainTopic(
        topic,
        arabic: arabic,
        cancelToken: cancel,
      );
      if (generation != _generation) return;
      final kind = answer.cached ? ChatKind.cached : ChatKind.live;
      _processing = (topic: topic, kind: kind, document: document);
      _append(
        ChatMessage(
          ChatRole.model,
          answer.text,
          kind: kind,
          arabic: arabic,
          actions: [?action],
          processing: document ? _disclosure(arabic) : null,
        ),
      );
      _log(live: !answer.cached);
    } on ReportAiException catch (error) {
      if (generation != _generation ||
          error.kind == ReportAiFailureKind.cancelled)
        return;
      final kind = error.kind == ReportAiFailureKind.unavailable
          ? ChatKind.unavailable
          : ChatKind.error;
      _processing = (topic: topic, kind: kind, document: document);
      _append(
        ChatMessage(
          ChatRole.model,
          arabic
              ? 'DeepSeek غير متاح الآن. حاول مرة أخرى.'
              : 'DeepSeek is unavailable for this answer. Try again.',
          kind: kind,
          arabic: arabic,
          actions: [?action],
          retryQuestion: retryQuestion,
          retryTopic: topic,
          retryDocument: document,
          processing: document ? _disclosure(arabic) : null,
        ),
      );
    } finally {
      if (generation == _generation) state = state.copyWith(sending: false);
      if (identical(_cancel, cancel)) _cancel = null;
    }
  }

  /// Sends a failed message again, without adding it to the conversation a
  /// second time.
  Future<void> retry(
    String question, {
    CareGuideTopic? topic,
    bool document = false,
    bool? arabic,
  }) async {
    if (state.sending) return;
    final messages = [...state.messages];
    if (messages.isNotEmpty &&
        (messages.last.kind == ChatKind.error ||
            messages.last.kind == ChatKind.unavailable) &&
        messages.last.retryQuestion == question) {
      messages.removeLast();
      state = state.copyWith(messages: messages);
    }
    if (topic != null) {
      await _requestGuide(
        topic,
        question,
        arabic: arabic ?? (isArabicText(question) || _appInArabic()),
        document: document,
      );
    } else {
      await _handle(question, _policyHistory());
    }
  }

  /// Leaves the document conversation.
  void leaveReport() => reset();

  void cancelAttachmentExplanation(String attachmentId) {
    if (state.sending && state.reportContext?.id == attachmentId) {
      _invalidate();
      state = const CareNavigatorState(messages: [_greeting]);
    }
  }

  /// Starts over: cancels anything in flight, the attachment included.
  void reset() {
    _invalidate();
    ref.read(documentAttachmentProvider.notifier).remove();
    state = const CareNavigatorState(messages: [_greeting]);
  }

  /// A factual question answered on this device from the document's own
  /// lines, labelled as not AI.
  ChatMessage _answerOnDevice(ReportContext context, String question) {
    final arabic = isArabicText(question);
    final pageMatch = RegExp(
      r'(?:\bpage\s+|الصفحة\s+)([0-9]+)',
      caseSensitive: false,
    ).firstMatch(question);
    if (pageMatch != null) {
      final number = int.parse(pageMatch[1]!);
      if (context.scannedText[number] case final scan?) {
        return ChatMessage(
          ChatRole.model,
          _scanNote(number, scan, arabic),
          kind: ChatKind.summary,
          arabic: arabic,
          processing: _disclosure(arabic),
        );
      }
    }
    final asksSummary = RegExp(
      r'\b(summari[sz]e|summary|overview)\b|لخص|لخّص|ملخص',
      caseSensitive: false,
    ).hasMatch(question);
    if (asksSummary) {
      return ChatMessage(
        ChatRole.model,
        summarizeReportOnDevice(context.text, title: context.title),
        kind: ChatKind.summary,
        arabic: arabic,
      );
    }
    final found = answerFromReportOnDevice(
      context.text,
      question,
      arabic: arabic,
    );
    return ChatMessage(
      ChatRole.model,
      found?.answer ?? AssistantText.notFound(arabic),
      kind: ChatKind.summary,
      quotes: found?.quotes ?? const [],
      supported: found != null,
      note: context.extractionPartial ? AssistantText.partial(arabic) : null,
      processing: _disclosure(arabic),
      arabic: arabic,
    );
  }

  Future<bool> _stillAuthorized(String recordId) async =>
      (await ref.read(recordRepositoryProvider).byId(recordId)).isOk;

  /// Creates the local document context before asking for any generic definition.
  Future<void> showLocalAttachment({
    required String id,
    required String title,
    required String text,
    required bool partial,
    bool stored = false,
    Uint8List? originalPdf,
    List<int> unreadablePages = const [],
    Map<int, String> scannedText = const {},
    bool ocrAvailable = false,
  }) async {
    _invalidate();
    _processing = null;
    final report = ReportContext(
      id: id,
      title: title,
      text: text,
      extractionPartial: partial,
      stored: stored,
      originalPdf: originalPdf,
      unreadablePages: unreadablePages,
      scannedText: scannedText,
      ocrAvailable: ocrAvailable,
    );
    state = CareNavigatorState(
      reportContext: report,
      messages: [
        if (state.reportContext == null) ...state.messages else _greeting,
        ChatMessage(ChatRole.user, '📎 $title', isDocument: true),
      ],
    );
    final arabic = _appInArabic();
    await _summarize(
      report,
      arabic ? 'لخص المستند' : 'Summarize this PDF',
      arabic: arabic,
    );
  }

  Future<void> _summarize(
    ReportContext report,
    String retryQuestion, {
    required bool arabic,
  }) async {
    // MyHealth AI first (from the text with identifiers removed); the
    // on-device summary when it is not available.
    if (await _summarizeWithAi(report, arabic: arabic)) {
      if (reportGuideTopic(report.conceptText) case final concept?) {
        await _requestGuide(
          concept,
          retryQuestion,
          arabic: arabic,
          document: true,
        );
      }
      return;
    }
    final summary = summarizeDocumentOnDevice(report.text, title: report.title);
    final points = conservativeReportFindings(report.text, arabic: arabic);
    final excerpts = points.isEmpty
        ? readableReportExcerpts(report.text)
        : const <String>[];
    final content = ReportSummaryContent(
      overview: [
        if (points.isEmpty)
          arabic
              ? 'لم أتمكن من مطابقة نتائج واضحة مع فحوصات مدعومة. راجع النص في المستند الأصلي.'
              : 'I could not reliably match any values to a supported test. Review the text in the original document.',
        if (points.isEmpty && report.text.isNotEmpty) summary.overview,
        for (final excerpt in excerpts)
          '${arabic ? 'يذكر المستند' : 'The document states'} “$excerpt”',
      ],
      findings: points,
      scanNotes: [
        for (final page in report.scannedText.entries)
          _scanNote(page.key, page.value, arabic),
      ],
    );
    _processing = (topic: null, kind: ChatKind.summary, document: true);
    _append(
      ChatMessage(
        ChatRole.model,
        content.text,
        reportSummary: content,
        kind: ChatKind.summary,
        arabic: arabic,
        note: report.unreadablePages.isNotEmpty
            ? (arabic
                  ? 'تعذرت قراءة الصفحات ${report.unreadablePages.join('، ')}. ${report.ocrAvailable ? 'جرّب نسخة أوضح.' : 'قراءة الصور المحلية غير متاحة الآن.'}'
                  : 'Could not read pages ${report.unreadablePages.join(', ')}. ${report.ocrAvailable ? 'Try a clearer scan.' : 'On-device scan reading is unavailable right now.'}')
            : report.extractionPartial
            ? AssistantText.partial(arabic)
            : null,
        processing: _disclosure(arabic),
        actions: [
          if (report.unreadablePages.isNotEmpty) AssistantAction.uploadReport,
        ],
      ),
    );
    if (reportGuideTopic(report.conceptText) case final concept?) {
      await _requestGuide(
        concept,
        retryQuestion,
        arabic: arabic,
        document: true,
      );
    }
  }

  String _scanNote(int page, String text, bool arabic) {
    final topic = reportGuideTopic(text);
    final name = topic == null ? null : guideTopicLabel(topic, arabic);
    if (arabic) {
      return name == null
          ? 'تمت قراءة جزء من الصفحة $page. راجع النص والقيم في المستند الأصلي.'
          : 'ظهر $name في الصفحة $page. راجع المستند الأصلي للتحقق من الأرقام.';
    }
    return name == null
        ? 'Some text was readable on page $page. Check the original for the wording and values.'
        : 'I could read $name on page $page. Check the original for the result and decimal point.';
  }

  /// The Explain button in Records: a clinic record is MyHealth's own and is
  /// explained from its data; a file the patient uploaded from elsewhere is not.
  Future<void> explainDocument(MedicalRecord record) async {
    if (state.sending) return;
    final generation = _generation;
    final stored =
        (await ref.read(recordRepositoryProvider).byId(record.id)).valueOrNull;
    if (stored == null || generation != _generation) return;
    final result = await ref
        .read(documentVerifierProvider)
        .verifyRecord(stored, language: _appInArabic() ? 'ar' : 'en');
    if (generation != _generation) return;
    if (result.document case final document?) {
      await showVerifiedDocument(
        id: record.id,
        title: document.title,
        facts: document.facts,
      );
    } else {
      showUnverifiedDocument(title: stored.title, check: result.check);
    }
  }

  /// The app's language (a summary has no patient wording to follow).
  bool _appInArabic() => Intl.getCurrentLocale().startsWith('ar');
}

/// Why a reply was made on this device instead of by the AI service.
String? offlineReason(
  GatewayReadiness readiness,
  bool arabic,
) => switch (readiness) {
  GatewayReadiness.available || GatewayReadiness.checking => null,
  GatewayReadiness.unconfigured =>
    arabic
        ? 'تم الرد على هذا الجهاز: خدمة الذكاء الاصطناعي غير مُعدّة في هذا الإصدار.'
        : 'Answered on this device: the AI service is not set up in this '
              'version.',
  GatewayReadiness.unreachable =>
    arabic
        ? 'تم الرد على هذا الجهاز: تعذّر الوصول إلى خدمة الذكاء الاصطناعي.'
        : 'Answered on this device: the AI service could not be reached.',
  GatewayReadiness.unauthorized =>
    arabic
        ? 'تم الرد على هذا الجهاز: خدمة الذكاء الاصطناعي لا تتعرّف على هذا التطبيق.'
        : 'Answered on this device: the AI service does not recognise '
              'this app.',
  GatewayReadiness.providerUnavailable =>
    arabic
        ? 'تم الرد على هذا الجهاز: خدمة الذكاء الاصطناعي غير متاحة الآن.'
        : 'Answered on this device: the AI service is not available right '
              'now.',
};

/// Live explanations read at most this many characters of a report.
const kReportExplainLimit = 12000;

const basicSummaryLabel =
    'Summary made on this device from the document text (not AI):';

/// A plain account of why a live request did not produce an answer.
String reportAiFailureMessage(ReportAiFailureKind kind) => switch (kind) {
  ReportAiFailureKind.unavailable =>
    "The AI service isn't set up in this version of the app.",
  ReportAiFailureKind.providerUnavailable =>
    "The AI service isn't available right now. You can try again later.",
  ReportAiFailureKind.unauthorized =>
    "The AI service doesn't recognise this app, so it can't answer.",
  ReportAiFailureKind.timeout =>
    'The AI service took too long to answer. You can try again.',
  ReportAiFailureKind.provider =>
    "The AI service couldn't produce an answer. You can try again.",
  ReportAiFailureKind.invalidResponse =>
    "The AI service sent an answer the app couldn't read. You can try again.",
  ReportAiFailureKind.rateLimited =>
    'Too many requests in a short time. Please wait a minute and try again.',
  ReportAiFailureKind.rejected =>
    "That request couldn't be sent (it may be too long).",
  ReportAiFailureKind.network =>
    "Couldn't reach the AI service. Check your connection and try again.",
  ReportAiFailureKind.cancelled => 'Cancelled.',
};

/// Disclosed whenever a lookup read only part of a long document.
String clippedReportNote(int length) =>
    'Note: this document is long, so only its first $kReportExplainLimit of '
    '$length characters were searched. Open the original in your Records '
    'for the full document.';

/// A plain summary of a document's text without an AI service (see
/// [summarizeReportOnDevice]).
String explainDocumentOffline(String text, {required String title}) =>
    summarizeReportOnDevice(text, title: title);

final careNavigatorProvider =
    NotifierProvider<CareNavigator, CareNavigatorState>(CareNavigator.new);

/// How the floating widget is showing:
///  - [edge]  the mascot's head peeking in from the nearest side (docked)
///  - [fab]   the round mascot button, ready to open
///  - [panel] the chat panel is open
/// Kept out of [CareNavigator] so toggling it doesn't rebuild the conversation.
enum CareNavView { edge, fab, panel }

final careNavigatorViewProvider = StateProvider<CareNavView>(
  (_) => CareNavView.fab,
);

/// Where the patient has parked the floating button. [dx] / [dy] are fractions
/// (0–1) of the free area (the safe area above the bottom navigation) — `dx`
/// is which side it gravitates to, `dy` its height. The default is the
/// lower-right corner, just above the bottom navigation. Persisted per device
/// so it stays where they put it.
class CareNavPlacement {
  const CareNavPlacement({this.dx = 1, this.dy = 1});

  final double dx;
  final double dy;

  /// The button (and, once docked, the head) sits on the right half.
  bool get onRight => dx >= 0.5;

  CareNavPlacement copyWith({double? dx, double? dy}) => CareNavPlacement(
    dx: (dx ?? this.dx).clamp(0.0, 1.0),
    dy: (dy ?? this.dy).clamp(0.0, 1.0),
  );

  /// Snap [dx] to whichever side is nearer — used when the button is released
  /// or the widget is dismissed to the edge.
  CareNavPlacement snappedToSide() => copyWith(dx: onRight ? 1 : 0);
}

const _placementKey = 'ui.careNav.placement';

class CareNavPlacementController extends Notifier<CareNavPlacement> {
  @override
  CareNavPlacement build() {
    final raw = ref.read(sharedPreferencesProvider).getString(_placementKey);
    if (raw == null) return const CareNavPlacement();
    final parts = raw.split(',');
    if (parts.length != 2) return const CareNavPlacement();
    return CareNavPlacement(
      dx: double.tryParse(parts[0]) ?? 1,
      dy: double.tryParse(parts[1]) ?? 1,
    );
  }

  void drag({double? dx, double? dy}) => state = state.copyWith(dx: dx, dy: dy);

  /// Persist the final resting place (called on drag end).
  Future<void> settle({bool snapToSide = false}) async {
    if (snapToSide) state = state.snappedToSide();
    await ref
        .read(sharedPreferencesProvider)
        .setString(_placementKey, '${state.dx},${state.dy}');
  }
}

final careNavPlacementProvider =
    NotifierProvider<CareNavPlacementController, CareNavPlacement>(
      CareNavPlacementController.new,
    );
