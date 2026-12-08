library;

import 'package:flutter/foundation.dart';

import '../../domain/entities/user.dart';

@immutable
class RecoveryMessage {
  const RecoveryMessage({
    required this.recipientAccountId,
    required this.sentTo,
    required this.code,
    required this.expiresAt,
    required this.sentAt,
  });

  final String recipientAccountId;

  final String sentTo;
  final String code;
  final DateTime expiresAt;
  final DateTime sentAt;
}

abstract interface class RecoveryDelivery {
  bool get isAvailable;

  Future<void> send({
    required User account,
    required String sentTo,
    required String code,
    required DateTime expiresAt,
  });
}

class UnavailableRecoveryDelivery implements RecoveryDelivery {
  const UnavailableRecoveryDelivery();

  @override
  bool get isAvailable => false;

  @override
  Future<void> send({
    required User account,
    required String sentTo,
    required String code,
    required DateTime expiresAt,
  }) async {
    throw StateError('No recovery delivery channel is configured.');
  }
}

class DemoRecoveryOutbox extends ChangeNotifier implements RecoveryDelivery {
  static const _keep = 5;
  final List<RecoveryMessage> _messages = [];

  List<RecoveryMessage> get messages => List.unmodifiable(_messages);

  @override
  bool get isAvailable => true;

  @override
  Future<void> send({
    required User account,
    required String sentTo,
    required String code,
    required DateTime expiresAt,
  }) async {
    _messages.insert(
      0,
      RecoveryMessage(
        recipientAccountId: account.id,
        sentTo: sentTo,
        code: code,
        expiresAt: expiresAt,
        sentAt: DateTime.now(),
      ),
    );
    if (_messages.length > _keep) _messages.removeLast();
    notifyListeners();
  }

  void clearFor(String accountId) {
    _messages.removeWhere((m) => m.recipientAccountId == accountId);
    notifyListeners();
  }

  void clear() {
    if (_messages.isEmpty) return;
    _messages.clear();
    notifyListeners();
  }
}
