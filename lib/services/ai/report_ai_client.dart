library;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum ReportAiFailureKind {
  unavailable,

  providerUnavailable,

  unauthorized,
  timeout,

  provider,

  invalidResponse,
  rateLimited,

  rejected,

  network,

  cancelled,
}

class ReportAiException implements Exception {
  const ReportAiException(this.kind);
  final ReportAiFailureKind kind;

  @override
  String toString() => 'ReportAiException($kind)';
}

enum GatewayReadiness {
  unconfigured,
  checking,

  available,
  unreachable,
  unauthorized,

  providerUnavailable,
}

class ReportCoverage {
  const ReportCoverage({
    required this.explainedChars,
    required this.totalChars,
    required this.complete,
  });

  factory ReportCoverage.fromJson(Map<String, dynamic>? json) => ReportCoverage(
    explainedChars: (json?['explainedChars'] as num?)?.toInt() ?? 0,
    totalChars: (json?['totalChars'] as num?)?.toInt() ?? 0,
    complete: json?['complete'] == true,
  );

  final int explainedChars;
  final int totalChars;
  final bool complete;
}

class ReportExplanation {
  const ReportExplanation({
    required this.answer,
    required this.coverage,
    this.quotes = const [],
    this.readable = true,
  });

  final String answer;
  final ReportCoverage coverage;
  final List<String> quotes;
  final bool readable;
}

class ReportAnswer {
  const ReportAnswer({
    required this.answer,
    required this.supported,
    required this.quotes,
    required this.coverage,
    this.action,
    this.actions = const [],
    this.refusal = false,
    this.note,
  });

  final String answer;
  final bool supported;
  final List<String> quotes;
  final ReportCoverage coverage;

  final String? action;
  final List<String> actions;

  final bool refusal;
  final String? note;
}

class ChatReply {
  const ChatReply({
    required this.reply,
    this.actions = const [],
    this.medical = false,
    this.emergency = false,
  });

  final String reply;

  final List<String> actions;

  final bool medical;
  final bool emergency;
}

class SummaryCoverage {
  const SummaryCoverage({
    required this.sourceChars,
    required this.processedChars,
    required this.complete,
  });

  factory SummaryCoverage.fromJson(Map<String, dynamic>? json) =>
      SummaryCoverage(
        sourceChars: (json?['sourceChars'] as num?)?.toInt() ?? 0,
        processedChars: (json?['processedChars'] as num?)?.toInt() ?? 0,
        complete: json?['complete'] == true,
      );

  final int sourceChars;
  final int processedChars;
  final bool complete;
}

class DocumentSummary {
  const DocumentSummary({
    required this.overview,
    required this.points,
    required this.coverage,
    this.quotes = const [],
    this.readable = true,
  });

  final String overview;
  final List<String> points;
  final List<String> quotes;
  final bool readable;
  final SummaryCoverage coverage;
}

class ReportTurn {
  const ReportTurn({required this.fromPatient, required this.text});
  final bool fromPatient;
  final String text;

  Map<String, String> toJson() => {
    'role': fromPatient ? 'user' : 'assistant',
    'text': text,
  };
}

abstract final class ReportAiLimits {
  static const maxTextChars = 50000;
  static const maxQuestionChars = 1000;
  static const maxHistoryTurns = 12;
  static const maxHistoryChars = 2000;

  static const maxSummaryChars = 120000;
}

typedef UploadProgress = void Function(int sent, int total);

abstract interface class ReportAiClient {
  bool get isConfigured;

  Future<GatewayReadiness> checkReadiness();

  Future<ChatReply> chat({
    required String message,
    required List<ReportTurn> history,
    CancelToken? cancelToken,
  });

  Future<DocumentSummary> summarizeDocument({
    required String text,
    required String fileName,
    required bool arabic,
    required int sourceChars,
    required bool extractionComplete,
    required String idempotencyKey,
    UploadProgress? onSendProgress,
    CancelToken? cancelToken,
  });

  Future<ReportExplanation> explain(String reportText, {bool arabic = false});

  Future<ReportAnswer> ask({
    required String reportText,
    required String question,
    required List<ReportTurn> history,
    CancelToken? cancelToken,
  });
}

class UnconfiguredReportAiClient implements ReportAiClient {
  const UnconfiguredReportAiClient();

  static Future<T> _no<T>() =>
      Future.error(const ReportAiException(ReportAiFailureKind.unavailable));

  @override
  bool get isConfigured => false;

  @override
  Future<GatewayReadiness> checkReadiness() async =>
      GatewayReadiness.unconfigured;

  @override
  Future<ChatReply> chat({
    required String message,
    required List<ReportTurn> history,
    CancelToken? cancelToken,
  }) => _no();

  @override
  Future<DocumentSummary> summarizeDocument({
    required String text,
    required String fileName,
    required bool arabic,
    required int sourceChars,
    required bool extractionComplete,
    required String idempotencyKey,
    UploadProgress? onSendProgress,
    CancelToken? cancelToken,
  }) => _no();

  @override
  Future<ReportExplanation> explain(String reportText, {bool arabic = false}) =>
      _no();

  @override
  Future<ReportAnswer> ask({
    required String reportText,
    required String question,
    required List<ReportTurn> history,
    CancelToken? cancelToken,
  }) => _no();
}

enum CareGuideTopic {
  bookAppointment,
  manageAppointment,
  viewRecords,
  messageCareTeam,
  viewPayments,
  viewDocuments,
  hemoglobin,
  hba1c,
  glucose,
  creatinine,
}

typedef CareGuideReply = ({String text, bool cached});

abstract interface class CareGuideClient {
  Future<CareGuideReply> explainTopic(
    CareGuideTopic topic, {
    required bool arabic,
    CancelToken? cancelToken,
  });
}

enum AssistantStatus {
  success('success'),
  clarificationRequired('clarification_required'),
  outOfScope('out_of_scope'),
  accessDenied('access_denied'),
  securityRejection('security_rejection'),
  informationUnavailable('information_unavailable'),
  error('error');

  const AssistantStatus(this.wire);
  final String wire;

  static AssistantStatus? fromWire(Object? value) {
    for (final s in values) {
      if (s.wire == value) return s;
    }
    return null;
  }
}

enum AssistantSource { deepseek, cache, local }

class AssistantReply {
  const AssistantReply({
    required this.message,
    required this.status,
    required this.source,
    this.targets = const [],
    this.emergency = false,
    this.medical = false,
    this.fixed = false,
    this.note,
  });

  final String message;
  final AssistantStatus status;
  final AssistantSource source;
  final List<String> targets;
  final bool emergency;
  final bool medical;
  final String? note;

  final bool fixed;
}

typedef AssistantTurn = ({bool fromUser, String text, List<String> targets});

abstract interface class InAppAssistantClient {
  Future<AssistantReply> converse({
    required String message,
    required List<AssistantTurn> history,
    required String role,
    required bool arabic,
    String? staffRole,
    bool hasDocument = false,
    CancelToken? cancelToken,
  });
}

abstract interface class DocumentAssistantClient {
  Future<DocumentSummary> summarizeRedacted({
    required String text,
    required bool arabic,
    required int sourceChars,
    required bool extractionComplete,
    required String idempotencyKey,
    CancelToken? cancelToken,
  });

  Future<ReportAnswer> askRedacted({
    required String text,
    required String question,
    required List<ReportTurn> history,
    CancelToken? cancelToken,
  });
}

class RecordFacts {
  const RecordFacts({
    required this.type,
    required this.language,
    required this.content,
    this.family = false,
    this.relationship,
  });

  final String type;
  final String language;
  final Map<String, Object?> content;

  final bool family;
  final String? relationship;

  bool get arabic => language == 'ar';

  Map<String, Object?> toJson() => {
    'type': type,
    'language': language,
    'content': content,
    'access': family ? 'family' : 'self',
    'relationship': ?relationship,
  };
}

class ExplanationSection {
  const ExplanationSection({required this.title, required this.lines});
  final String title;
  final List<String> lines;
}

class DocumentExplanation {
  const DocumentExplanation({
    required this.status,
    required this.message,
    required this.sections,
    required this.targets,
    required this.arabic,
    required this.live,
    this.quotes = const [],
    this.level,
    this.disclaimer,
    this.emergency = false,
  });

  final String status;
  final String message;
  final List<ExplanationSection> sections;
  final List<String> quotes;

  final List<String> targets;
  final bool arabic;

  final bool live;

  final String? level;
  final String? disclaimer;
  final bool emergency;

  bool get urgent => level == 'documented_urgent';
  bool get refusal => status == 'medical_refusal';

  String get text => [
    message,
    for (final s in sections)
      [if (s.title.isNotEmpty) s.title, ...s.lines].join('\n'),
  ].where((p) => p.trim().isNotEmpty).join('\n\n');
}

abstract interface class RecordDocumentClient {
  Future<DocumentExplanation> explainRecord(
    RecordFacts facts, {
    bool? arabic,
    bool simple = false,
    CancelToken? cancelToken,
  });

  Future<DocumentExplanation> followupRecord(
    RecordFacts facts, {
    required String question,
    required List<ReportTurn> history,
    required bool arabic,
    CancelToken? cancelToken,
  });
}

abstract final class AssistantLimits {
  static const maxHistoryTurns = 20;
  static const maxTurnChars = 2000;
  static const maxTargets = 3;
}

class GatewayReportAiClient
    implements
        ReportAiClient,
        CareGuideClient,
        InAppAssistantClient,
        DocumentAssistantClient,
        RecordDocumentClient {
  GatewayReportAiClient({
    required String origin,
    required String token,
    Dio? dio,
    this.readinessTimeout = const Duration(seconds: 6),
    this.allowLegacyText = true,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: origin,
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 150),
               headers: {'Authorization': 'Bearer $token'},
               validateStatus: (_) => true,
             ),
           );

  final Dio _dio;
  final Duration readinessTimeout;
  final bool allowLegacyText;

  void _requireLegacyText() {
    if (!allowLegacyText)
      throw const ReportAiException(ReportAiFailureKind.rejected);
  }

  @override
  bool get isConfigured => true;

  @override
  Future<CareGuideReply> explainTopic(
    CareGuideTopic topic, {
    required bool arabic,
    CancelToken? cancelToken,
  }) async {
    final data = await _send(
      'POST',
      '/v1/care-guide',
      body: {'topic': topic.name, 'lang': arabic ? 'ar' : 'en'},
      cancelToken: cancelToken,
    );
    final answer = data['answer'];
    final source = data['source'];
    if (answer is! String ||
        answer.trim().isEmpty ||
        (source != 'deepseek' && source != 'cache')) {
      throw const ReportAiException(ReportAiFailureKind.invalidResponse);
    }
    return (text: answer.trim(), cached: source == 'cache');
  }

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
    final turns = history
        .where((t) => t.text.trim().isNotEmpty)
        .toList()
        .reversed
        .take(AssistantLimits.maxHistoryTurns)
        .toList()
        .reversed;
    final data = await _send(
      'POST',
      '/v1/assistant',
      body: {
        'message': _bounded(message, ReportAiLimits.maxQuestionChars),
        'history': [
          for (final t in turns)
            {
              'role': t.fromUser ? 'user' : 'assistant',
              'text': _bounded(t.text.trim(), AssistantLimits.maxTurnChars),
              if (!t.fromUser && t.targets.isNotEmpty)
                'targets': t.targets.take(AssistantLimits.maxTargets).toList(),
            },
        ],
        'role': role,
        'staffRole': ?staffRole,
        'lang': arabic ? 'ar' : 'en',
        if (hasDocument) 'context': {'hasDocument': true},
      },
      cancelToken: cancelToken,
    );
    final text = data['message'];
    final status = AssistantStatus.fromWire(data['status']);
    final source = switch (data['source']) {
      'deepseek' => AssistantSource.deepseek,
      'cache' => AssistantSource.cache,
      'local' => AssistantSource.local,
      _ => null,
    };
    final actions = data['actions'];
    if (text is! String ||
        text.trim().isEmpty ||
        status == null ||
        source == null ||
        (actions != null && actions is! List)) {
      throw const ReportAiException(ReportAiFailureKind.invalidResponse);
    }
    return AssistantReply(
      message: text.trim(),
      status: status,
      source: source,
      targets: [
        for (final a in (actions as List? ?? const []))
          if (a is Map && a['type'] == 'navigate' && a['target_id'] is String)
            a['target_id'] as String,
      ],
      emergency: data['emergency'] == true,
      medical: data['medical'] == true,
      fixed: data['fixed'] == true,
      note: data['note'] is String ? data['note'] as String : null,
    );
  }

  @override
  Future<DocumentSummary> summarizeRedacted({
    required String text,
    required bool arabic,
    required int sourceChars,
    required bool extractionComplete,
    required String idempotencyKey,
    CancelToken? cancelToken,
  }) async {
    final sent = _bounded(text, ReportAiLimits.maxSummaryChars);
    final data = await _send(
      'POST',
      '/v1/assistant/document/summarize',
      body: {
        'text': sent,
        'lang': arabic ? 'ar' : 'en',
        'sourceChars': sourceChars < sent.length ? sent.length : sourceChars,
        'extractionComplete': extractionComplete && sent.length == text.length,
      },
      options: Options(headers: {'Idempotency-Key': idempotencyKey}),
      cancelToken: cancelToken,
    );
    final overview = data['overview'];
    if (overview is! String || overview.trim().isEmpty) {
      throw const ReportAiException(ReportAiFailureKind.invalidResponse);
    }
    return DocumentSummary(
      overview: overview.trim(),
      points: _strings(data['points']),
      quotes: _strings(data['quotes']),
      readable: data['readable'] != false,
      coverage: SummaryCoverage.fromJson(
        (data['coverage'] as Map?)?.cast<String, dynamic>(),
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
    final data = await _send(
      'POST',
      '/v1/assistant/document/ask',
      body: {
        'text': _bounded(text, ReportAiLimits.maxTextChars),
        'question': _bounded(question, ReportAiLimits.maxQuestionChars),
        'history': _turns(history),
      },
      cancelToken: cancelToken,
    );
    final answer = data['answer'];
    if (answer is! String || answer.trim().isEmpty) {
      throw const ReportAiException(ReportAiFailureKind.invalidResponse);
    }
    final action = data['action'];
    return ReportAnswer(
      answer: answer.trim(),
      supported: data['supported'] == true,
      quotes: _strings(data['quotes']),
      action: action is String ? action : null,
      actions: _strings(data['actions']),
      refusal: data['refusal'] == true || data['medical'] == true,
      note: data['note'] is String ? data['note'] as String : null,
      coverage: ReportCoverage.fromJson(
        (data['coverage'] as Map?)?.cast<String, dynamic>(),
      ),
    );
  }

  static String _bounded(String text, int max) =>
      text.length > max ? text.substring(0, max) : text;

  static ReportAiFailureKind _forDio(DioException e) => switch (e.type) {
    DioExceptionType.cancel => ReportAiFailureKind.cancelled,
    DioExceptionType.connectionTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.sendTimeout => ReportAiFailureKind.timeout,
    _ => ReportAiFailureKind.network,
  };

  static ReportAiFailureKind _forStatus(int status, Object? body) {
    final code = body is Map ? body['code'] : null;
    switch (code) {
      case 'unauthorized' || 'origin_not_allowed':
        return ReportAiFailureKind.unauthorized;
      case 'not_configured' || 'provider_unavailable':
        return ReportAiFailureKind.providerUnavailable;
      case 'rate_limited' || 'provider_busy':
        return ReportAiFailureKind.rateLimited;
      case 'provider_timeout':
        return ReportAiFailureKind.timeout;
      case 'invalid' || 'too_large':
        return ReportAiFailureKind.rejected;
      case 'provider_failed' || 'invalid_reply':
        return ReportAiFailureKind.provider;
    }
    return switch (status) {
      401 || 403 => ReportAiFailureKind.unauthorized,
      503 => ReportAiFailureKind.providerUnavailable,
      404 => ReportAiFailureKind.unavailable,
      429 => ReportAiFailureKind.rateLimited,
      400 || 413 || 415 => ReportAiFailureKind.rejected,
      504 => ReportAiFailureKind.timeout,
      _ => ReportAiFailureKind.provider,
    };
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Options? options,
    UploadProgress? onSendProgress,
    CancelToken? cancelToken,
  }) async {
    final Response<dynamic> response;
    try {
      response = await _dio.request<dynamic>(
        path,
        data: body,
        options: (options ?? Options()).copyWith(method: method),
        onSendProgress: onSendProgress,
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      throw ReportAiException(_forDio(e));
    }
    final status = response.statusCode ?? 0;
    if (status == 200) {
      if (response.data is Map) {
        return (response.data as Map).cast<String, dynamic>();
      }
      throw const ReportAiException(ReportAiFailureKind.invalidResponse);
    }
    throw ReportAiException(_forStatus(status, response.data));
  }

  @override
  Future<DocumentExplanation> explainRecord(
    RecordFacts facts, {
    bool? arabic,
    bool simple = false,
    CancelToken? cancelToken,
  }) async => _explanation(
    await _send(
      'POST',
      '/v1/assistant/document/explain-record',
      body: {
        ...facts.toJson(),
        'lang': ?(arabic == null ? null : (arabic ? 'ar' : 'en')),
        if (simple) 'simple': true,
      },
      cancelToken: cancelToken,
    ),
  );

  @override
  Future<DocumentExplanation> followupRecord(
    RecordFacts facts, {
    required String question,
    required List<ReportTurn> history,
    required bool arabic,
    CancelToken? cancelToken,
  }) async => _explanation(
    await _send(
      'POST',
      '/v1/assistant/document/followup-record',
      body: {
        ...facts.toJson(),
        'question': _bounded(question, ReportAiLimits.maxQuestionChars),
        'history': _turns(history),
        'lang': arabic ? 'ar' : 'en',
      },
      cancelToken: cancelToken,
    ),
  );

  static DocumentExplanation _explanation(Map<String, dynamic> data) {
    final message = data['message'];
    if (message is! String || message.trim().isEmpty) {
      throw const ReportAiException(ReportAiFailureKind.invalidResponse);
    }
    String? str(Object? v) =>
        v is String && v.trim().isNotEmpty ? v.trim() : null;
    final sections = <ExplanationSection>[
      for (final s
          in (data['sections'] is List ? data['sections'] as List : const []))
        if (s is Map)
          ExplanationSection(
            title: str(s['title']) ?? '',
            lines: [
              ?str(s['content']),
              for (final i
                  in (s['items'] is List ? s['items'] as List : const []))
                if (i is Map)
                  '• ${[if (str(i['label']) != null && str(i['value']) != null) '${str(i['label'])}: ${str(i['value'])}' else ?(str(i['label']) ?? str(i['value'])), ?str(i['detail']), ?str(i['note']), ?str(i['flag'])].join(' · ')}',
            ],
          ),
    ];
    final health = data['health_status'];
    return DocumentExplanation(
      status: str(data['status']) ?? 'success',
      message: message.trim(),
      sections: sections,
      quotes: _strings(data['quotes']),
      targets: [
        for (final a
            in (data['actions'] is List ? data['actions'] as List : const []))
          if (a is Map && a['type'] == 'navigate' && a['target_id'] is String)
            a['target_id'] as String,
      ],
      arabic: data['lang'] == 'ar',
      live: data['source'] == 'deepseek',
      level: health is Map ? str(health['level']) : null,
      disclaimer: str(data['disclaimer']),
      emergency: data['emergency'] == true,
    );
  }

  static List<String> _strings(Object? raw) => [
    for (final q in (raw is List ? raw : const []))
      if (q is String) q,
  ];

  static List<Map<String, String>> _turns(List<ReportTurn> history) {
    final kept = history
        .where((t) => t.text.trim().isNotEmpty)
        .toList()
        .reversed
        .take(ReportAiLimits.maxHistoryTurns)
        .toList()
        .reversed;
    return [
      for (final t in kept)
        ReportTurn(
          fromPatient: t.fromPatient,
          text: _bounded(t.text, ReportAiLimits.maxHistoryChars),
        ).toJson(),
    ];
  }

  @override
  Future<GatewayReadiness> checkReadiness() async {
    try {
      final data = await _send(
        'GET',
        '/v1/health',
        options: Options(
          sendTimeout: readinessTimeout,
          receiveTimeout: readinessTimeout,
        ),
      ).timeout(readinessTimeout);
      return (allowLegacyText
              ? data['chat'] == true
              : data['careGuide'] == true || data['assistant'] == true)
          ? GatewayReadiness.available
          : GatewayReadiness.providerUnavailable;
    } on ReportAiException catch (e) {
      return switch (e.kind) {
        ReportAiFailureKind.unauthorized => GatewayReadiness.unauthorized,
        ReportAiFailureKind.providerUnavailable =>
          GatewayReadiness.providerUnavailable,
        _ => GatewayReadiness.unreachable,
      };
    } on Object {
      return GatewayReadiness.unreachable;
    }
  }

  @override
  Future<ChatReply> chat({
    required String message,
    required List<ReportTurn> history,
    CancelToken? cancelToken,
  }) async {
    _requireLegacyText();
    final data = await _send(
      'POST',
      '/v1/chat',
      body: {'message': message, 'history': _turns(history)},
      cancelToken: cancelToken,
    );
    final reply = data['reply'];
    if (reply is! String || reply.trim().isEmpty) {
      throw const ReportAiException(ReportAiFailureKind.invalidResponse);
    }
    return ChatReply(
      reply: reply.trim(),
      actions: _strings(data['actions']),
      medical: data['medical'] == true,
      emergency: data['emergency'] == true,
    );
  }

  @override
  Future<DocumentSummary> summarizeDocument({
    required String text,
    required String fileName,
    required bool arabic,
    required int sourceChars,
    required bool extractionComplete,
    required String idempotencyKey,
    UploadProgress? onSendProgress,
    CancelToken? cancelToken,
  }) async {
    _requireLegacyText();
    final sent = _bounded(text, ReportAiLimits.maxSummaryChars);
    final data = await _send(
      'POST',
      '/v1/documents/summarize',
      body: {
        'text': sent,
        'lang': arabic ? 'ar' : 'en',
        'fileName': fileName,
        'sourceChars': sourceChars < sent.length ? sent.length : sourceChars,
        'extractionComplete': extractionComplete && sent.length == text.length,
      },
      options: Options(headers: {'Idempotency-Key': idempotencyKey}),
      onSendProgress: onSendProgress,
      cancelToken: cancelToken,
    );
    final overview = data['overview'];
    if (overview is! String || overview.trim().isEmpty) {
      throw const ReportAiException(ReportAiFailureKind.invalidResponse);
    }
    return DocumentSummary(
      overview: overview.trim(),
      points: _strings(data['points']),
      quotes: _strings(data['quotes']),
      readable: data['readable'] != false,
      coverage: SummaryCoverage.fromJson(
        (data['coverage'] as Map?)?.cast<String, dynamic>(),
      ),
    );
  }

  @override
  Future<ReportExplanation> explain(
    String reportText, {
    bool arabic = false,
  }) async {
    _requireLegacyText();
    final data = await _send(
      'POST',
      '/v1/reports/explain',
      body: {
        'text': _bounded(reportText, ReportAiLimits.maxSummaryChars),
        'lang': arabic ? 'ar' : 'en',
      },
    );
    final answer = data['answer'];
    if (answer is! String || answer.trim().isEmpty) {
      throw const ReportAiException(ReportAiFailureKind.invalidResponse);
    }
    return ReportExplanation(
      answer: answer.trim(),
      quotes: _strings(data['quotes']),
      readable: data['readable'] != false,
      coverage: ReportCoverage.fromJson(
        (data['coverage'] as Map?)?.cast<String, dynamic>(),
      ),
    );
  }

  @override
  Future<ReportAnswer> ask({
    required String reportText,
    required String question,
    required List<ReportTurn> history,
    CancelToken? cancelToken,
  }) async {
    _requireLegacyText();
    final data = await _send(
      'POST',
      '/v1/reports/chat',
      body: {
        'text': _bounded(reportText, ReportAiLimits.maxTextChars),
        'question': question,
        'history': _turns(history),
      },
      cancelToken: cancelToken,
    );
    final answer = data['answer'];
    if (answer is! String || answer.trim().isEmpty) {
      throw const ReportAiException(ReportAiFailureKind.invalidResponse);
    }
    final action = data['action'];
    return ReportAnswer(
      answer: answer.trim(),
      supported: data['supported'] == true,
      quotes: _strings(data['quotes']),
      action: action is String ? action : null,
      actions: _strings(data['actions']),
      refusal: data['refusal'] == true || data['medical'] == true,
      coverage: ReportCoverage.fromJson(
        (data['coverage'] as Map?)?.cast<String, dynamic>(),
      ),
    );
  }
}

const _origin = String.fromEnvironment('REPORT_AI_ORIGIN');
const _token = String.fromEnvironment('REPORT_AI_CLIENT_TOKEN');

final reportAiClientProvider = Provider<ReportAiClient>((ref) {
  final origin = Uri.tryParse(_origin);
  final valid =
      origin != null &&
      origin.hasScheme &&
      (origin.scheme == 'https' ||
          origin.host == 'localhost' ||
          origin.host == '127.0.0.1') &&
      _token.length >= 32;
  return valid
      ? GatewayReportAiClient(
          origin: _origin,
          token: _token,
          allowLegacyText: false,
        )
      : const UnconfiguredReportAiClient();
});
