library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';

import '../../core/utils/ids.dart';
import '../../domain/enums.dart';
import '../../domain/repositories/notification_repository.dart';
import '../db/app_database.dart';
import '../db/tables/sync.dart';

abstract final class OutboxTypes {
  static const deliverNotification = 'notification.deliver';
}

class Outbox {
  Outbox(this._db, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  Future<String> enqueueNotification(NewNotification n) {
    return enqueue(OutboxTypes.deliverNotification, {
      'recipientId': n.recipientId,
      'category': n.category.name,
      'title': n.title,
      'body': n.body,
      'deepLink': n.deepLink,
      'createdAt': (n.createdAt ?? _now()).toIso8601String(),
    });
  }

  Future<String> enqueue(String type, Map<String, Object?> payload) async {
    final id = newId('evt');
    final now = _now();
    await _db
        .into(_db.outboxEvents)
        .insert(
          OutboxEventsCompanion.insert(
            id: id,
            type: type,
            payload: jsonEncode(payload),
            createdAt: now,
            nextAttemptAt: now,
          ),
        );
    return id;
  }
}

typedef OutboxHandler =
    Future<void> Function(OutboxEventRow event, Map<String, Object?> payload);

class OutboxDispatcher {
  OutboxDispatcher(
    this._db, {
    Map<String, OutboxHandler>? handlers,
    DateTime Function()? now,
    this.maxAttempts = 8,
  }) : _now = now ?? DateTime.now {
    _handlers = {
      OutboxTypes.deliverNotification: _deliverNotification,
      ...?handlers,
    };
  }

  final AppDatabase _db;
  final DateTime Function() _now;
  final int maxAttempts;
  late final Map<String, OutboxHandler> _handlers;
  Future<int>? _running;

  static Duration backoff(int attempt) =>
      Duration(seconds: min(3600, pow(2, attempt).toInt()));

  Future<int> drain() {
    final running = _running;
    if (running != null) return running;
    final run = _drain().whenComplete(() => _running = null);
    _running = run;
    return run;
  }

  void kick() => unawaited(drain().catchError((Object _) => 0));

  Future<int> _drain() async {
    var delivered = 0;
    final due =
        await (_db.select(_db.outboxEvents)
              ..where(
                (e) =>
                    e.status.equalsValue(OutboxStatus.pending) &
                    e.nextAttemptAt.isSmallerOrEqualValue(_now()),
              )
              ..orderBy([(e) => OrderingTerm(expression: e.createdAt)]))
            .get();
    for (final event in due) {
      if (await _deliver(event)) delivered++;
    }
    if (autoRetry) await _armRetry();
    return delivered;
  }

  bool autoRetry = false;
  Timer? _retry;

  Future<void> _armRetry() async {
    _retry?.cancel();
    _retry = null;
    final next =
        await (_db.select(_db.outboxEvents)
              ..where((e) => e.status.equalsValue(OutboxStatus.pending))
              ..orderBy([(e) => OrderingTerm(expression: e.nextAttemptAt)])
              ..limit(1))
            .getSingleOrNull();
    if (next == null) return;
    final wait = next.nextAttemptAt.difference(_now());
    _retry = Timer(wait.isNegative ? Duration.zero : wait, kick);
  }

  void dispose() {
    autoRetry = false;
    _retry?.cancel();
    _retry = null;
  }

  Future<bool> _deliver(OutboxEventRow event) async {
    final attempts = event.attempts + 1;
    final handler = _handlers[event.type];
    try {
      if (handler == null) {
        throw StateError('No handler for ${event.type}');
      }
      final payload = jsonDecode(event.payload) as Map<String, Object?>;
      await handler(event, payload);
      await (_db.update(
        _db.outboxEvents,
      )..where((e) => e.id.equals(event.id))).write(
        OutboxEventsCompanion(
          status: const Value(OutboxStatus.delivered),
          attempts: Value(attempts),
          deliveredAt: Value(_now()),
          lastError: const Value(null),
        ),
      );
      return true;
    } on Object catch (error) {
      final exhausted = attempts >= maxAttempts;
      await (_db.update(
        _db.outboxEvents,
      )..where((e) => e.id.equals(event.id))).write(
        OutboxEventsCompanion(
          status: Value(exhausted ? OutboxStatus.failed : OutboxStatus.pending),
          attempts: Value(attempts),
          nextAttemptAt: Value(_now().add(backoff(attempts))),
          lastError: Value(error.runtimeType.toString()),
        ),
      );
      onFailure?.call(exhausted: exhausted);
      return false;
    }
  }

  void Function({required bool exhausted})? onFailure;

  Future<void> _deliverNotification(
    OutboxEventRow event,
    Map<String, Object?> p,
  ) async {
    await _db
        .into(_db.notifications)
        .insert(
          NotificationsCompanion.insert(
            id: newId('ntf'),
            recipientId: p['recipientId']! as String,
            category: NotificationCategory.values.byName(
              p['category']! as String,
            ),
            title: p['title']! as String,
            body: p['body']! as String,
            deepLink: Value(p['deepLink'] as String?),
            createdAt: Value(DateTime.parse(p['createdAt']! as String)),
            sourceEventId: Value(event.id),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }
}
