library;

import 'package:drift/drift.dart';

import '../../core/result.dart';
import '../../core/utils/ids.dart';
import '../../data/db/app_database.dart';
import '../../domain/enums.dart';

class ReminderPlan {
  const ReminderPlan(this.offsetBeforeSlot, this.kind, this.channel);

  final Duration offsetBeforeSlot;
  final ReminderKind kind;
  final ReminderChannel channel;
}

const deliverableReminderChannels = {
  ReminderChannel.inApp,
  ReminderChannel.push,
};

Set<ReminderChannel> reminderChannelsFor(Set<ReminderChannel>? enabled) => {
  ReminderChannel.inApp,
  if (enabled == null || enabled.contains(ReminderChannel.push))
    ReminderChannel.push,
};

List<ReminderPlan> reminderPlanFor(RiskBand band) {
  switch (band) {
    case RiskBand.low:
      return const [
        ReminderPlan(
          Duration(hours: 24),
          ReminderKind.standard,
          ReminderChannel.push,
        ),
      ];
    case RiskBand.medium:
      return const [
        ReminderPlan(
          Duration(hours: 48),
          ReminderKind.standard,
          ReminderChannel.push,
        ),
        ReminderPlan(
          Duration(hours: 3),
          ReminderKind.standard,
          ReminderChannel.push,
        ),
      ];
    case RiskBand.high:
      return const [
        ReminderPlan(
          Duration(days: 5),
          ReminderKind.confirmRequest,
          ReminderChannel.push,
        ),
        ReminderPlan(
          Duration(hours: 24),
          ReminderKind.escalated,
          ReminderChannel.push,
        ),
        ReminderPlan(
          Duration(hours: 2),
          ReminderKind.escalated,
          ReminderChannel.push,
        ),
      ];
  }
}

class ReminderScheduler {
  ReminderScheduler(this._db);

  final AppDatabase _db;

  Future<Result<int>> scheduleFor({
    required String appointmentId,
    required DateTime slotStart,
    required RiskBand band,
    Set<ReminderChannel>? enabledChannels,
  }) {
    return Result.guardAsync(() async {
      await (_db.update(_db.reminders)..where(
            (r) =>
                r.appointmentId.equals(appointmentId) &
                r.deliveryStatus.equalsValue(ReminderDeliveryStatus.queued),
          ))
          .write(
            const RemindersCompanion(
              deliveryStatus: Value(ReminderDeliveryStatus.suppressed),
            ),
          );

      final now = DateTime.now();
      var written = 0;
      final channels = reminderChannelsFor(enabledChannels);
      for (final plan in reminderPlanFor(band)) {
        final at = slotStart.subtract(plan.offsetBeforeSlot);
        if (at.isBefore(now)) continue;
        for (final channel in channels) {
          await _db
              .into(_db.reminders)
              .insert(
                RemindersCompanion.insert(
                  id: newId('rem'),
                  appointmentId: appointmentId,
                  scheduledFor: at,
                  channel: channel,
                  kind: Value(plan.kind),
                ),
              );
          written++;
        }
      }
      return written;
    });
  }

  Future<List<ReminderRow>> due({DateTime? asOf}) {
    final at = asOf ?? DateTime.now();
    return (_db.select(_db.reminders)
          ..where(
            (r) =>
                r.deliveryStatus.equalsValue(ReminderDeliveryStatus.queued) &
                r.scheduledFor.isSmallerOrEqualValue(at),
          )
          ..orderBy([(r) => OrderingTerm(expression: r.scheduledFor)]))
        .get();
  }

  Future<void> markSent(String reminderId) async {
    final row = await (_db.select(
      _db.reminders,
    )..where((r) => r.id.equals(reminderId))).getSingle();
    await (_db.update(
      _db.reminders,
    )..where((r) => r.id.equals(reminderId))).write(
      RemindersCompanion(
        sentAt: Value(DateTime.now()),
        deliveryStatus: const Value(ReminderDeliveryStatus.delivered),
        deliveryAttempts: Value(row.deliveryAttempts + 1),
        lastError: const Value(null),
      ),
    );
  }

  Future<void> markFailed(String reminderId, String error) async {
    final row = await (_db.select(
      _db.reminders,
    )..where((r) => r.id.equals(reminderId))).getSingle();
    await (_db.update(
      _db.reminders,
    )..where((r) => r.id.equals(reminderId))).write(
      RemindersCompanion(
        deliveryStatus: const Value(ReminderDeliveryStatus.failed),
        deliveryAttempts: Value(row.deliveryAttempts + 1),
        lastError: Value(error),
      ),
    );
  }

  Future<void> retry(String reminderId) {
    return (_db.update(
      _db.reminders,
    )..where((r) => r.id.equals(reminderId))).write(
      const RemindersCompanion(
        deliveryStatus: Value(ReminderDeliveryStatus.queued),
        lastError: Value(null),
      ),
    );
  }
}
