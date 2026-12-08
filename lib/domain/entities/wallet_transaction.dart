library;

import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums.dart';

part 'wallet_transaction.freezed.dart';

@freezed
abstract class WalletTransaction with _$WalletTransaction {
  const factory WalletTransaction({
    required String id,
    required String patientId,
    required WalletTransactionType type,

    required double amount,
    required DateTime createdAt,

    String? method,

    String? invoiceId,
  }) = _WalletTransaction;

  const WalletTransaction._();

  double get signedAmount =>
      type == WalletTransactionType.topUp ? amount : -amount;
}
