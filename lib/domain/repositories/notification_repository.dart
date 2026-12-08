library;

import '../../core/result.dart';
import '../entities/entities.dart';
import '../enums.dart';

class NewNotification {
  const NewNotification({
    required this.recipientId,
    required this.category,
    required this.title,
    required this.body,
    this.deepLink,
    this.createdAt,
  });

  final String recipientId;
  final NotificationCategory category;
  final String title;
  final String body;
  final String? deepLink;
  final DateTime? createdAt;
}

enum NotificationAudience { allPatients, allStaff, everyone }

abstract interface class NotificationRepository {
  Future<Result<List<AppNotification>>> forRecipient(String recipientId);

  Stream<List<AppNotification>> watchForRecipient(String recipientId);

  Future<Result<void>> markRead({
    required String id,
    required String recipientId,
  });

  Future<Result<void>> markAllRead(String recipientId);

  Future<Result<String>> send(NewNotification notification);

  Future<Result<int>> broadcast({
    required NotificationAudience audience,
    required NotificationCategory category,
    required String title,
    required String body,
    String? deepLink,
  });

  Future<Result<DeliveryHealth>> deliveryHealth();

  Future<Result<int>> retryFailedDeliveries();
}

class DeliveryHealth {
  const DeliveryHealth({
    required this.failedSideEffects,
    required this.failedReminders,
    required this.overdueReminders,
    this.oldestProblemAt,
  });

  final int failedSideEffects;
  final int failedReminders;

  final int overdueReminders;
  final DateTime? oldestProblemAt;

  int get total => failedSideEffects + failedReminders + overdueReminders;
}
