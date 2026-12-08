library;

import '../../core/result.dart';
import '../enums.dart';

class PharmacyOrder {
  const PharmacyOrder({
    required this.medicationId,
    required this.patientId,
    required this.patientName,
    required this.prescriberName,
    required this.name,
    required this.startDate,
    this.dose,
    this.frequency,
    this.lastOutcome,
    this.lastOutcomeAt,
    this.clarificationPending = false,
    this.orderedUnits,
  });

  final String medicationId;
  final String patientId;
  final String patientName;
  final String prescriberName;
  final String name;
  final String? dose;
  final String? frequency;
  final DateTime startDate;

  final DispenseOutcome? lastOutcome;
  final DateTime? lastOutcomeAt;
  final bool clarificationPending;
  final int? orderedUnits;

  bool get isDispensed => lastOutcome == DispenseOutcome.dispensed;
}

class DispenseInput {
  const DispenseInput({
    required this.medicationId,
    required this.outcome,
    required this.patientVerified,
    required this.idempotencyKey,
    this.quantity,
    this.batch,
    this.expiry,
    this.note,
    this.stockBatchId,
    this.units,
  });

  final String medicationId;
  final DispenseOutcome outcome;

  final bool patientVerified;
  final String idempotencyKey;

  final String? quantity;
  final String? batch;
  final DateTime? expiry;

  final String? note;

  final String? stockBatchId;

  final int? units;
}

class StockBatch {
  const StockBatch({
    required this.id,
    required this.itemName,
    required this.batch,
    required this.expiry,
    required this.quantity,
    required this.unit,
    required this.receivedAt,
    this.version = 1,
  });

  final String id;
  final String itemName;
  final String batch;
  final DateTime expiry;
  final int quantity;
  final String unit;
  final DateTime receivedAt;
  final int version;

  bool isExpired(DateTime now) =>
      !expiry.isAfter(DateTime(now.year, now.month, now.day));

  bool expiresSoon(DateTime now, {int days = 30}) =>
      !isExpired(now) && expiry.isBefore(now.add(Duration(days: days)));

  bool matches(String orderName) {
    final a = itemName.toLowerCase().trim();
    final b = orderName.toLowerCase().trim();
    return a.isNotEmpty && (b.contains(a) || a.contains(b));
  }
}

class ReceiveStockInput {
  const ReceiveStockInput({
    required this.itemName,
    required this.batch,
    required this.expiry,
    required this.quantity,
    required this.idempotencyKey,
    this.unit = 'units',
  });

  final String itemName;
  final String batch;
  final DateTime expiry;
  final int quantity;
  final String unit;
  final String idempotencyKey;
}

abstract interface class PharmacyRepository {
  Future<Result<List<PharmacyOrder>>> queue({int limit = 100});

  Future<Result<DateTime>> record(DispenseInput input);

  Future<Result<List<StockBatch>>> stock();

  Future<Result<StockBatch>> receive(ReceiveStockInput input);
}
