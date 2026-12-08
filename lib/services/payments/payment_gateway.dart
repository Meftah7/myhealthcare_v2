library;

import 'dart:async';

import 'package:drift/drift.dart';

import '../../core/utils/ids.dart';
import '../../data/db/app_database.dart';

enum GatewayStatus { captured, declined, refunded }

class GatewayOutcome {
  const GatewayOutcome({
    required this.status,
    required this.providerReference,
    this.declineCode,
  });

  final GatewayStatus status;
  final String providerReference;

  final String? declineCode;

  bool get succeeded => status != GatewayStatus.declined;
}

class GatewayCard {
  const GatewayCard({required this.last4, this.digits, this.token});

  final String last4;

  final String? digits;

  final String? token;
}

class GatewayUnavailable implements Exception {
  const GatewayUnavailable([this.message = 'Payment provider unreachable']);
  final String message;
  @override
  String toString() => 'GatewayUnavailable($message)';
}

abstract interface class PaymentGateway {
  String get providerName;

  bool get isSimulated;

  Future<GatewayOutcome> charge({
    required String reference,
    required int amountFils,
    required GatewayCard card,
  });

  Future<GatewayOutcome> refund({
    required String reference,
    required String chargeProviderReference,
    required int amountFils,
  });

  Future<GatewayOutcome?> lookup(String reference);
}

enum SimulatedFault { unreachable, responseLost }

class SimulatedPaymentGateway implements PaymentGateway {
  SimulatedPaymentGateway(this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  final List<SimulatedFault> pendingFaults = [];

  static const declinedCard = '4000000000000002';
  static const insufficientFundsCard = '4000000000009995';

  @override
  String get providerName => 'simulated-card';

  @override
  bool get isSimulated => true;

  SimulatedFault? _nextFault() =>
      pendingFaults.isEmpty ? null : pendingFaults.removeAt(0);

  @override
  Future<GatewayOutcome> charge({
    required String reference,
    required int amountFils,
    required GatewayCard card,
  }) async {
    final fault = _nextFault();
    if (fault == SimulatedFault.unreachable) throw const GatewayUnavailable();
    final existing = await lookup(reference);
    if (existing != null) {
      if (fault == SimulatedFault.responseLost) {
        throw const GatewayUnavailable('Response lost');
      }
      return existing;
    }
    final decline = switch (card.digits) {
      declinedCard => 'card_declined',
      insufficientFundsCard => 'insufficient_funds',
      _ => null,
    };
    final outcome = GatewayOutcome(
      status: decline == null ? GatewayStatus.captured : GatewayStatus.declined,
      providerReference: newId('sim_ch'),
      declineCode: decline,
    );
    await _record(reference, 'charge', outcome, amountFils);
    if (fault == SimulatedFault.responseLost) {
      throw const GatewayUnavailable('Response lost');
    }
    return outcome;
  }

  @override
  Future<GatewayOutcome> refund({
    required String reference,
    required String chargeProviderReference,
    required int amountFils,
  }) async {
    final fault = _nextFault();
    if (fault == SimulatedFault.unreachable) throw const GatewayUnavailable();
    final existing = await lookup(reference);
    if (existing != null) return existing;

    final charge =
        await (_db.select(_db.simulatedGatewayCharges)..where(
              (c) =>
                  c.providerReference.equals(chargeProviderReference) &
                  c.operation.equals('charge') &
                  c.status.equals('captured'),
            ))
            .getSingleOrNull();
    final refunded = await _refundedFils(chargeProviderReference);
    final ok = charge != null && refunded + amountFils <= charge.amountFils;
    final outcome = GatewayOutcome(
      status: ok ? GatewayStatus.refunded : GatewayStatus.declined,
      providerReference: newId('sim_re'),
      declineCode: ok ? null : 'refund_exceeds_charge',
    );
    await _record(
      reference,
      'refund',
      outcome,
      amountFils,
      parent: chargeProviderReference,
    );
    if (fault == SimulatedFault.responseLost) {
      throw const GatewayUnavailable('Response lost');
    }
    return outcome;
  }

  @override
  Future<GatewayOutcome?> lookup(String reference) async {
    final row = await (_db.select(
      _db.simulatedGatewayCharges,
    )..where((c) => c.reference.equals(reference))).getSingleOrNull();
    if (row == null) return null;
    return GatewayOutcome(
      status: GatewayStatus.values.byName(row.status),
      providerReference: row.providerReference,
      declineCode: row.declineCode,
    );
  }

  Future<int> _refundedFils(String chargeProviderReference) async {
    final rows =
        await (_db.select(_db.simulatedGatewayCharges)..where(
              (c) =>
                  c.parentProviderReference.equals(chargeProviderReference) &
                  c.status.equals('refunded'),
            ))
            .get();
    return rows.fold<int>(0, (sum, r) => sum + r.amountFils);
  }

  Future<void> _record(
    String reference,
    String operation,
    GatewayOutcome outcome,
    int amountFils, {
    String? parent,
  }) {
    return _db
        .into(_db.simulatedGatewayCharges)
        .insert(
          SimulatedGatewayChargesCompanion.insert(
            reference: reference,
            providerReference: outcome.providerReference,
            operation: operation,
            status: outcome.status.name,
            amountFils: amountFils,
            declineCode: Value(outcome.declineCode),
            parentProviderReference: Value(parent),
            createdAt: _now(),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }
}
