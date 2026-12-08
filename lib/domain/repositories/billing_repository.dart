library;

import '../../core/data/contracts.dart';
import '../../core/result.dart';
import '../entities/entities.dart';
import '../enums.dart';

class CardPayment {
  const CardPayment({
    required this.cardNumber,
    required this.cardHolder,
    required this.expiryMonth,
    required this.expiryYear,
    required this.cvc,
  });

  final String cardNumber;
  final String cardHolder;
  final int expiryMonth;
  final int expiryYear;
  final String cvc;

  String get digits => cardNumber.replaceAll(RegExp(r'\D'), '');

  String get last4 {
    final d = digits;
    return d.length >= 4 ? d.substring(d.length - 4) : d;
  }

  String get maskedDescriptor => 'Card ····$last4';

  String get brand {
    final d = digits;
    if (d.startsWith('4')) return 'Visa';
    if (RegExp(r'^(5[1-5]|2[2-7])').hasMatch(d)) return 'Mastercard';
    if (RegExp(r'^3[47]').hasMatch(d)) return 'Amex';
    if (d.startsWith('6')) return 'Discover';
    return 'Card';
  }
}

class NewInvoice {
  const NewInvoice({
    required this.patientId,
    required this.subtotal,
    this.taxRate = 10,
    this.appointmentId,
    this.dueDate,
    this.notes,
  });

  final String patientId;
  final double subtotal;
  final double taxRate;
  final String? appointmentId;
  final DateTime? dueDate;
  final String? notes;
}

abstract interface class BillingRepository {
  Future<Result<List<Invoice>>> forPatient(String patientId);

  Future<Result<List<Invoice>>> all({InvoiceStatus? status});

  Future<Result<Invoice>> byId(String id);

  Future<Result<Invoice>> setStatus({
    required String id,
    required InvoiceStatus status,
    int? expectedVersion,
  });

  bool get paymentsAreSimulated;

  Future<Result<List<PaymentTransaction>>> transactions({
    String? invoiceId,
    String? patientId,
  });

  Future<Result<int>> reconcile({String? patientId, String? transactionId});

  Future<Result<Invoice>> recordOfflinePayment({
    required String invoiceId,
    required String receiptReference,
    String? note,
    IdempotencyKey? idempotencyKey,
  });

  Future<Result<PaymentTransaction>> refund({
    required String transactionId,
    required double amount,
    required String reason,
    IdempotencyKey? idempotencyKey,
  });

  Future<Result<Invoice>> pay({
    required String invoiceId,
    required String patientId,
    required CardPayment payment,
    IdempotencyKey? idempotencyKey,
  });

  Future<Result<Invoice>> payWithSavedCard({
    required String invoiceId,
    required String patientId,
    required String cardId,
    required String cvc,
    IdempotencyKey? idempotencyKey,
  });

  Future<Result<Invoice>> issue(
    NewInvoice invoice, {
    IdempotencyKey? idempotencyKey,
  });

  Future<Result<List<PaymentMethod>>> cardsFor(String patientId);

  Future<Result<PaymentMethod>> addCard({
    required String patientId,
    required CardPayment card,
  });

  Future<Result<void>> removeCard({
    required String id,
    required String patientId,
  });

  Future<Result<void>> setDefaultCard({
    required String id,
    required String patientId,
  });

  Future<Result<double>> walletBalance(String patientId);

  Future<Result<double>> topUpWallet({
    required String patientId,
    required double amount,
    required CardPayment card,
    IdempotencyKey? idempotencyKey,
  });

  Future<Result<double>> topUpWalletWithSavedCard({
    required String patientId,
    required double amount,
    required String cardId,
    required String cvc,
    IdempotencyKey? idempotencyKey,
  });

  Future<Result<Invoice>> payWithWallet({
    required String invoiceId,
    required String patientId,
    IdempotencyKey? idempotencyKey,
  });
}
