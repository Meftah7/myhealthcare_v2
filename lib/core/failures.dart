library;

import 'package:flutter/foundation.dart';

@immutable
sealed class Failure {
  const Failure(this.message, {this.cause, this.stackTrace});

  final String message;

  final Object? cause;
  final StackTrace? stackTrace;

  @override
  String toString() => '$runtimeType($message)';
}

class DatabaseFailure extends Failure {
  const DatabaseFailure(super.message, {super.cause, super.stackTrace});
}

class PartialOperationFailure extends Failure {
  PartialOperationFailure({
    required this.completed,
    required this.total,
    required this.failure,
  }) : super(failure.message);
  final int completed;
  final int total;
  final Failure failure;
}

class NetworkFailure extends Failure {
  const NetworkFailure(super.message, {super.cause, super.stackTrace});
}

class AuthFailure extends Failure {
  const AuthFailure(super.message, {super.cause, super.stackTrace});
}

class AccessDeniedFailure extends AuthFailure {
  const AccessDeniedFailure([
    super.message = 'You do not have access to this.',
  ]);
}

class SessionExpiredFailure extends AuthFailure {
  const SessionExpiredFailure([
    super.message = 'Your session has ended. Please sign in again.',
  ]);
}

class ReauthRequiredFailure extends AuthFailure {
  const ReauthRequiredFailure([
    super.message = 'Please confirm your password to continue.',
  ]);
}

class ConflictFailure extends Failure {
  const ConflictFailure(
    super.message, {
    this.currentVersion,
    super.cause,
    super.stackTrace,
  });

  final int? currentVersion;
}

class DuplicateUploadFailure extends ConflictFailure {
  const DuplicateUploadFailure(this.recordId)
    : super('This original file has already been uploaded for this patient.');
  final String recordId;
}

class OfflineFailure extends NetworkFailure {
  const OfflineFailure([
    super.message = 'You appear to be offline. Showing the last saved data.',
  ]);
}

class PaymentPendingFailure extends Failure {
  const PaymentPendingFailure([
    super.message =
        'We could not confirm this payment yet. You have not been charged '
        'twice — we will check with the payment provider and update the bill.',
  ]) : transactionId = null;

  const PaymentPendingFailure.forTransaction(
    String this.transactionId, [
    super.message =
        'We could not confirm this payment yet. You have not been charged '
        'twice — we will check with the payment provider and update the bill.',
  ]);

  final String? transactionId;
}

class PaymentDeclinedFailure extends Failure {
  const PaymentDeclinedFailure(super.message, {this.code});

  final String? code;
}

class NotFoundFailure extends Failure {
  const NotFoundFailure(super.message, {super.cause, super.stackTrace});
}

class ValidationFailure extends Failure {
  const ValidationFailure(
    super.message, {
    this.fieldErrors = const {},
    super.cause,
    super.stackTrace,
  });

  final Map<String, String> fieldErrors;
}

class AiFailure extends Failure {
  const AiFailure(super.message, {super.cause, super.stackTrace});
}

class FileFailure extends Failure {
  const FileFailure(super.message, {super.cause, super.stackTrace});
}

class SharedModeUnavailableFailure extends Failure {
  const SharedModeUnavailableFailure([
    super.message =
        'Not available in shared mode yet. This feature still needs a server '
        'adapter; no local data is used.',
  ]);
}

class UnexpectedFailure extends Failure {
  const UnexpectedFailure(super.message, {super.cause, super.stackTrace});

  factory UnexpectedFailure.from(Object error, [StackTrace? stackTrace]) {
    return UnexpectedFailure(
      'Something went wrong. Please try again.',
      cause: error,
      stackTrace: stackTrace,
    );
  }
}
