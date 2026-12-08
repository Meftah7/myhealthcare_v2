library;

import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums.dart';

part 'invoice.freezed.dart';

@freezed
abstract class Invoice with _$Invoice {
  const factory Invoice({
    required String id,
    required String patientId,
    required double subtotal,

    required double taxRate,
    required double taxAmount,
    required double totalAmount,
    required InvoiceStatus status,
    required DateTime issuedAt,
    String? appointmentId,
    DateTime? dueDate,
    DateTime? paidAt,

    String? paymentMethod,
    String? notes,
    @Default(1) int version,
  }) = _Invoice;

  const Invoice._();

  bool get isOverdue {
    if (status != InvoiceStatus.pending) return false;
    final due = dueDate;
    return due != null && due.isBefore(DateTime.now());
  }

  bool get isPayable => status == InvoiceStatus.pending;

  bool get isOutstanding => status == InvoiceStatus.pending;
}
