library;

import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../di.dart';
import '../failures.dart';
import '../observability/operational_metrics.dart';
import '../result.dart';

OperationalMetrics? operationalMetricsOf(BuildContext context) {
  try {
    return ProviderScope.containerOf(
      context,
      listen: false,
    ).read(operationalMetricsProvider);
  } on Object {
    return null;
  }
}

void _recordMutationFailure(BuildContext context, RecoveryAction action) {
  final metrics = operationalMetricsOf(context);
  if (metrics == null) return;
  recordSafely(
    metrics,
    action == RecoveryAction.checkStatus
        ? OperationalSignal.reconciliationPending
        : OperationalSignal.saveFailed,
    workflow: 'mutation',
    reasonCode: action.name.toLowerCase(),
  );
}

enum RecoveryAction { none, retry, reload, signIn, checkStatus }

@immutable
class FailureFeedback {
  const FailureFeedback(this.message, this.action);
  final String message;
  final RecoveryAction action;
}

FailureFeedback describeFailure(AppLocalizations t, Object error) {
  return switch (error) {
    PartialOperationFailure(:final completed, :final total, :final failure) =>
      FailureFeedback(
        '${t.partialOperationProgress(completed, total)} ${describeFailure(t, failure).message}',
        describeFailure(t, failure).action,
      ),
    AccessDeniedFailure() => FailureFeedback(
      t.accessDeniedBody,
      RecoveryAction.none,
    ),
    SessionExpiredFailure() => FailureFeedback(
      t.feedbackSessionExpired,
      RecoveryAction.signIn,
    ),
    ReauthRequiredFailure() => FailureFeedback(
      t.feedbackReauthRequired,
      RecoveryAction.none,
    ),
    ConflictFailure() => FailureFeedback(
      t.feedbackConflict,
      RecoveryAction.reload,
    ),
    PaymentPendingFailure() => FailureFeedback(
      t.paymentStillConfirming,
      RecoveryAction.checkStatus,
    ),
    NetworkFailure() => FailureFeedback(
      t.feedbackOffline,
      RecoveryAction.retry,
    ),
    ValidationFailure(:final message) ||
    SharedModeUnavailableFailure(:final message) ||
    NotFoundFailure(:final message) ||
    PaymentDeclinedFailure(:final message) ||
    FileFailure(
      :final message,
    ) => FailureFeedback(message, RecoveryAction.none),
    Failure(:final message) => FailureFeedback(message, RecoveryAction.retry),
    _ => FailureFeedback(t.feedbackUnexpected, RecoveryAction.retry),
  };
}

String recoveryLabel(AppLocalizations t, RecoveryAction action) =>
    switch (action) {
      RecoveryAction.retry => t.tryAgain,
      RecoveryAction.reload => t.reloadAction,
      RecoveryAction.signIn => t.signInAgainAction,
      RecoveryAction.checkStatus => t.checkPaymentStatusAction,
      RecoveryAction.none => '',
    };

void showMutationFeedback(
  BuildContext context,
  Result<Object?> result, {
  String? success,
  VoidCallback? onRetry,
  VoidCallback? onReload,
  VoidCallback? onSignIn,
  VoidCallback? onCheckStatus,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final t = AppLocalizations.of(context)!;
  switch (result) {
    case Ok():
      if (success != null) {
        messenger.showSnackBar(SnackBar(content: Text(success)));
      }
    case Err(:final failure):
      final feedback = describeFailure(t, failure);
      _recordMutationFailure(context, feedback.action);
      final callback = switch (feedback.action) {
        RecoveryAction.retry => onRetry,
        RecoveryAction.reload => onReload,
        RecoveryAction.signIn => onSignIn,
        RecoveryAction.checkStatus => onCheckStatus,
        RecoveryAction.none => null,
      };
      messenger.showSnackBar(
        SnackBar(
          content: Text(feedback.message),
          action: callback == null
              ? null
              : SnackBarAction(
                  label: recoveryLabel(t, feedback.action),
                  onPressed: callback,
                ),
        ),
      );
  }
}
