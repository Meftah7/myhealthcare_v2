/// Administrator review queues on the shared server: issued sick-leave
/// certificates and online payment submissions.
///
/// The server decides everything here: who may read a queue, whether a
/// decision is still possible (stale versions and second decisions are 409s)
/// and, for payments, what the payment provider actually settled. The
/// client only shows that state and sends a decision with an idempotency
/// key that is reused when the same action is retried.
library;

import 'dart:typed_data';

import '../../core/data/contracts.dart';
import '../../core/failures.dart';
import '../../core/result.dart';
import 'shared_client.dart';

enum SharedReviewStatus { pending, confirmed, returned }

class SharedSickLeaveReview {
  const SharedSickLeaveReview({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.issuerName,
    required this.issuedAt,
    required this.startDate,
    required this.endDate,
    required this.version,
    required this.status,
    this.pdfReady = false,
    this.validity = 'valid',
    this.reviewerName,
    this.reviewedAt,
    this.reason,
  });

  factory SharedSickLeaveReview.fromJson(Map<String, dynamic> j) =>
      SharedSickLeaveReview(
        id: j['id'] as String,
        patientId: j['patientId'] as String,
        patientName: j['patientName'] as String,
        issuerName: j['issuerName'] as String,
        issuedAt: DateTime.parse(j['issuedAt'] as String).toLocal(),
        startDate: DateTime.parse(j['startDate'] as String),
        endDate: DateTime.parse(j['endDate'] as String),
        version: (j['version'] as num).toInt(),
        status: SharedReviewStatus.values.byName(j['status'] as String),
        pdfReady: j['pdfReady'] == true,
        validity: (j['validity'] as String?) ?? 'valid',
        reviewerName: j['reviewerName'] as String?,
        reviewedAt: j['reviewedAt'] == null
            ? null
            : DateTime.parse(j['reviewedAt'] as String).toLocal(),
        reason: j['reason'] as String?,
      );

  final String id;
  final String patientId;
  final String patientName;
  final String issuerName;
  final DateTime issuedAt;

  /// Leave dates are calendar days, not instants.
  final DateTime startDate;
  final DateTime endDate;
  final int version;
  final SharedReviewStatus status;
  final bool pdfReady;
  final String validity;
  final String? reviewerName;
  final DateTime? reviewedAt;
  final String? reason;

  /// Inclusive day count, as on the certificate.
  int get days => endDate.difference(startDate).inDays + 1;
  bool get isPending => status == SharedReviewStatus.pending;
}

/// Whether the server can check online payments with a provider.
enum OnlineVerification { notConfigured, simulated, live }

enum OnlinePaymentStatus { pending, confirmed, rejected }

class SharedOnlinePayment {
  const SharedOnlinePayment({
    required this.id,
    required this.invoiceId,
    required this.patientId,
    required this.patientName,
    required this.invoiceAmountFils,
    required this.invoicePaidFils,
    required this.amountFils,
    required this.provider,
    required this.reference,
    required this.status,
    required this.submittedAt,
    required this.version,
    this.invoiceDescription,
    this.invoiceStatus = 'outstanding',
    this.proof,
    this.receiptReference,
    this.lastCheckedAt,
    this.lastOutcome,
    this.decidedByName,
    this.decidedAt,
  });

  factory SharedOnlinePayment.fromJson(Map<String, dynamic> j) {
    DateTime? at(Object? v) =>
        v == null ? null : DateTime.parse(v as String).toLocal();
    return SharedOnlinePayment(
      id: j['id'] as String,
      invoiceId: j['invoiceId'] as String,
      invoiceDescription: j['invoiceDescription'] as String?,
      patientId: j['patientId'] as String,
      patientName: j['patientName'] as String,
      invoiceAmountFils: (j['invoiceAmountFils'] as num).toInt(),
      invoicePaidFils: (j['invoicePaidFils'] as num).toInt(),
      invoiceStatus: (j['invoiceStatus'] as String?) ?? 'outstanding',
      amountFils: (j['amountFils'] as num).toInt(),
      provider: j['provider'] as String,
      reference: j['reference'] as String,
      proof: j['proof'] as String?,
      receiptReference: j['receiptReference'] as String?,
      status: OnlinePaymentStatus.values.byName(j['status'] as String),
      submittedAt: at(j['submittedAt'])!,
      lastCheckedAt: at(j['lastCheckedAt']),
      lastOutcome: j['lastOutcome'] as String?,
      decidedByName: j['decidedByName'] as String?,
      decidedAt: at(j['decidedAt']),
      version: (j['version'] as num).toInt(),
    );
  }

  final String id;
  final String invoiceId;
  final String? invoiceDescription;
  final String patientId;
  final String patientName;
  final int invoiceAmountFils;
  final int invoicePaidFils;
  final String invoiceStatus;
  final int amountFils;
  final String provider;
  final String reference;
  final String? proof;

  /// The ledger payment created on confirmation, which is its receipt.
  final String? receiptReference;
  final OnlinePaymentStatus status;
  final DateTime submittedAt;
  final DateTime? lastCheckedAt;

  /// The last provider answer that changed nothing: `unavailable`,
  /// `inconclusive`, `amountMismatch` or `exceedsBalance`.
  final String? lastOutcome;
  final String? decidedByName;
  final DateTime? decidedAt;
  final int version;

  int get differenceFils => invoiceAmountFils - amountFils;
  int get balanceFils => invoiceAmountFils - invoicePaidFils;
  bool get isPending => status == OnlinePaymentStatus.pending;
}

class SharedOnlinePaymentQueue {
  const SharedOnlinePaymentQueue({
    required this.verification,
    required this.rows,
    this.provider,
  });

  final OnlineVerification verification;
  final String? provider;
  final List<SharedOnlinePayment> rows;
}

/// Formats integer fils as BHD with three decimals.
String formatFils(int fils) {
  final sign = fils < 0 ? '-' : '';
  final value = fils.abs();
  return '$sign${value ~/ 1000}.${(value % 1000).toString().padLeft(3, '0')} BHD';
}

class SharedAdminReviewRepository {
  SharedAdminReviewRepository(this.client);

  final SharedClient client;

  Future<Result<T>> _guard<T>(Future<T> Function() body) async {
    try {
      return Ok(await body());
    } on Failure catch (failure) {
      return Err(failure);
    } catch (error, stack) {
      return Err(UnexpectedFailure.from(error, stack));
    }
  }

  Future<Result<List<SharedSickLeaveReview>>> sickLeaveReviews({
    bool history = false,
  }) => _guard(() async {
    final rows =
        await client.request(
              '/api/sick-leave-reviews',
              query: {'view': history ? 'history' : 'pending'},
            )
            as List<dynamic>;
    return [
      for (final row in rows.cast<Map<String, dynamic>>())
        SharedSickLeaveReview.fromJson(row),
    ];
  });

  /// The issued certificate as a PDF. Throws the server's [Failure], which
  /// the preview button shows with a retry.
  Future<Uint8List> sickLeavePdf(String documentId) async =>
      await client.request(
            '/api/sick-leave-reviews/${Uri.encodeComponent(documentId)}/pdf',
            binary: true,
          )
          as Uint8List;

  Future<Result<SharedSickLeaveReview>> decideSickLeave(
    SharedSickLeaveReview review, {
    required bool confirm,
    required IdempotencyKey key,
    String? reason,
  }) => _guard(() async {
    final row =
        await client.request(
              '/api/sick-leave-reviews/${Uri.encodeComponent(review.id)}/decision',
              method: 'POST',
              body: {
                'decision': confirm ? 'confirm' : 'return',
                'reason': ?reason,
                'expectedVersion': review.version,
                'idempotencyKey': key.value,
              },
            )
            as Map<String, dynamic>;
    return SharedSickLeaveReview.fromJson(row);
  });

  Future<Result<SharedOnlinePaymentQueue>> onlinePayments({
    bool history = false,
    String query = '',
  }) => _guard(() async {
    final data =
        await client.request(
              '/api/online-payments',
              query: {
                'view': history ? 'history' : 'pending',
                if (query.trim().isNotEmpty) 'query': query.trim(),
              },
            )
            as Map<String, dynamic>;
    return SharedOnlinePaymentQueue(
      verification: OnlineVerification.values.byName(
        data['verification'] as String,
      ),
      provider: data['provider'] as String?,
      rows: [
        for (final row
            in (data['rows'] as List<dynamic>).cast<Map<String, dynamic>>())
          SharedOnlinePayment.fromJson(row),
      ],
    );
  });

  /// Asks the server to verify [payment] with the payment provider. A
  /// pending result means the provider gave no usable answer; nothing was
  /// recorded.
  Future<Result<SharedOnlinePayment>> verifyOnlinePayment(
    SharedOnlinePayment payment, {
    required IdempotencyKey key,
  }) => _guard(() async {
    final row =
        await client.request(
              '/api/online-payments/${Uri.encodeComponent(payment.id)}/verify',
              method: 'POST',
              body: {
                'expectedVersion': payment.version,
                'idempotencyKey': key.value,
              },
            )
            as Map<String, dynamic>;
    return SharedOnlinePayment.fromJson(row);
  });
}
