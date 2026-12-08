library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di.dart';
import '../../../core/failures.dart';
import '../../../core/result.dart';
import '../../../domain/entities/entities.dart';
import '../../auth/application/session.dart';

final myNotificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream<List<AppNotification>>.empty();
  return ref.watch(notificationRepositoryProvider).watchForRecipient(user.id);
});

final unreadNotificationCountProvider = Provider<int?>((ref) {
  final feed = ref.watch(myNotificationsProvider);
  if (feed.hasError || !feed.hasValue) return null;
  return feed.requireValue.where((n) => !n.isRead).length;
});

class NotificationController {
  NotificationController(this._ref);
  final Ref _ref;

  String? get _recipientId => _ref.read(currentUserProvider)?.id;

  Future<Result<void>> markRead(String id) async {
    final recipientId = _recipientId;
    if (recipientId == null) {
      return const Err(AuthFailure('Sign in to read notifications.'));
    }
    return _ref
        .read(notificationRepositoryProvider)
        .markRead(id: id, recipientId: recipientId);
  }

  Future<Result<void>> markAllRead() async {
    final recipientId = _recipientId;
    if (recipientId == null) {
      return const Err(AuthFailure('Sign in to read notifications.'));
    }
    return _ref.read(notificationRepositoryProvider).markAllRead(recipientId);
  }
}

final notificationControllerProvider = Provider<NotificationController>(
  NotificationController.new,
);
