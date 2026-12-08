library;

import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums.dart';

part 'feedback.freezed.dart';

@freezed
abstract class UserFeedback with _$UserFeedback {
  const factory UserFeedback({
    required String id,
    required FeedbackCategory category,
    required String message,
    required FeedbackStatus status,
    required DateTime createdAt,

    String? reporterId,
    String? reporterName,
    String? reporterEmail,

    String? handledByAdminId,
    DateTime? handledAt,
  }) = _UserFeedback;

  const UserFeedback._();

  bool get isOpen => status == FeedbackStatus.open;
}
