// End to end against the real Node shared server (synthetic data only): the
// administrator review queues the admin Home and Requests/Payments screens
// read. A doctor issues a sick-leave certificate; the admin previews,
// confirms or returns it. A patient submits an online payment; the admin
// confirms it against the (test-only) simulated provider, and retries never
// add a second ledger payment.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/core/data/contracts.dart';
import 'package:myhealthcare/core/failures.dart';
import 'package:myhealthcare/data/remote/shared_admin_reviews.dart';
import 'package:myhealthcare/data/remote/shared_client.dart';

const _password = 'Synthetic-Test-Password-2026!';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  late Process server;
  late String origin;
  late Map<String, dynamic> seeded;

  setUpAll(() async {
    server = await Process.start('node', [
      'services/shared_api/test_server.mjs',
      _password,
      'reviews',
    ]);
    final line = await server.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .first
        .timeout(const Duration(seconds: 20));
    seeded = jsonDecode(line) as Map<String, dynamic>;
    origin = 'http://127.0.0.1:${seeded['port']}';
  });

  tearDownAll(() async {
    await server.stdin.close();
    await server.exitCode.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        server.kill();
        return 0;
      },
    );
  });

  Future<SharedClient> signIn(String email) async {
    final client = SharedClient(origin, endSessionOnForbidden: false);
    await client.login(email, _password);
    return client;
  }

  Future<Map<String, dynamic>> post(
    SharedClient c,
    String path,
    Map<String, dynamic> body,
  ) async =>
      (await c.request(path, method: 'POST', body: body))
          as Map<String, dynamic>;

  /// The doctor's existing issuance flow: prepare, submit, approve, issue.
  Future<String> issueSickLeave(SharedClient admin, String start) async {
    final doctor = await signIn('doctor@shared.demo');
    await post(admin, '/api/reauthenticate', {'password': _password});
    await post(doctor, '/api/reauthenticate', {'password': _password});
    final template = await post(admin, '/api/templates', {
      'type': 'sickLeaveCertificate',
      'language': 'en',
      'disclosure': 'employer',
      'approved': true,
      'reason': 'Synthetic test approval only',
      'wording':
          '{patientName} attended on {visitDate}. Leave from {startDate} to {endDate}.',
    });
    final request = await post(doctor, '/api/requests', {
      'patientId': seeded['patient'],
      'visitId': seeded['visit'],
      'templateId': template['id'],
      'content': {'startDate': start, 'endDate': start},
      'idempotencyKey': IdempotencyKey.generate().value,
    });
    var version = 1;
    late Map<String, dynamic> issued;
    for (final action in ['submit', 'approve', 'issue']) {
      issued = await post(doctor, '/api/requests/${request['id']}/$action', {
        'expectedVersion': version++,
        'idempotencyKey': IdempotencyKey.generate().value,
      });
    }
    return issued['id'] as String;
  }

  test('sick-leave review: queue, PDF preview, confirm, history, return '
      'with a reason, and server-side authorization', () async {
    final admin = await signIn('admin@shared.demo');
    final reviews = SharedAdminReviewRepository(admin);
    final first = await issueSickLeave(admin, '2026-11-20');
    final second = await issueSickLeave(admin, '2026-11-21');

    final pending = (await reviews.sickLeaveReviews()).valueOrNull!;
    expect(pending.map((r) => r.id), [first, second]);
    final item = pending.first;
    expect(item.patientName, 'Synthetic Patient');
    expect(item.issuerName, 'Synthetic Doctor');
    expect(item.days, 1);

    final pdf = await reviews.sickLeavePdf(first);
    expect(ascii.decode(pdf.sublist(0, 5)), '%PDF-');

    final key = IdempotencyKey.generate();
    final confirmed = (await reviews.decideSickLeave(
      item,
      confirm: true,
      key: key,
    )).valueOrNull!;
    expect(confirmed.status, SharedReviewStatus.confirmed);
    expect(confirmed.reviewerName, 'Synthetic Admin');
    // Retrying with the same key returns the recorded decision.
    expect(
      (await reviews.decideSickLeave(
        item,
        confirm: true,
        key: key,
      )).valueOrNull!.reviewedAt,
      confirmed.reviewedAt,
    );
    // A second decision on the same document is refused.
    expect(
      (await reviews.decideSickLeave(
        item,
        confirm: false,
        reason: 'Late',
        key: IdempotencyKey.generate(),
      )).failureOrNull,
      isA<ConflictFailure>(),
    );
    expect((await reviews.sickLeaveReviews()).valueOrNull!.length, 1);
    expect(
      (await reviews.sickLeaveReviews(history: true)).valueOrNull!.single.id,
      first,
    );

    final returned = (await reviews.decideSickLeave(
      (await reviews.sickLeaveReviews()).valueOrNull!.single,
      confirm: false,
      reason: 'Leave date does not match the visit.',
      key: IdempotencyKey.generate(),
    )).valueOrNull!;
    expect(returned.status, SharedReviewStatus.returned);
    expect(returned.reason, 'Leave date does not match the visit.');
    expect((await reviews.sickLeaveReviews()).valueOrNull, isEmpty);
    final doctor = await signIn('doctor@shared.demo');
    final notes = (await doctor.request('/api/notifications')) as List;
    expect(
      notes.any(
        (n) => '${(n as Map)['message']}'.contains(
          'returned for correction: Leave date does not match the visit.',
        ),
      ),
      isTrue,
    );

    for (final email in ['patient@shared.demo', 'reception@shared.demo']) {
      final other = SharedAdminReviewRepository(await signIn(email));
      expect(
        (await other.sickLeaveReviews()).failureOrNull,
        isA<AccessDeniedFailure>(),
        reason: email,
      );
      await expectLater(
        other.sickLeavePdf(second),
        throwsA(isA<AccessDeniedFailure>()),
      );
    }
  });

  test('online payments: the provider confirms once; retries and failures '
      'never add a payment', () async {
    final admin = await signIn('admin@shared.demo');
    final patient = await signIn('patient@shared.demo');
    final reviews = SharedAdminReviewRepository(admin);
    Future<Map<String, dynamic>> bill() => post(admin, '/api/invoices', {
      'patientId': seeded['patient'],
      'description': 'Synthetic consultation',
      'amountFils': 12500,
      'idempotencyKey': IdempotencyKey.generate().value,
    });
    Future<void> submit(String invoice, String reference) =>
        post(patient, '/api/invoices/$invoice/online-payments', {
          'amountFils': 12500,
          'reference': reference,
          'idempotencyKey': IdempotencyKey.generate().value,
        });
    final paid = await bill(), failing = await bill(), down = await bill();
    await submit(paid['id'] as String, 'SIM-OK-12500-E2E');
    await submit(failing['id'] as String, 'SIM-FAIL-E2E');
    await submit(down['id'] as String, 'SIM-DOWN-E2E');

    final queue = (await reviews.onlinePayments()).valueOrNull!;
    expect(queue.verification, OnlineVerification.simulated);
    expect(queue.rows, hasLength(3));
    expect(
      (await reviews.onlinePayments(query: 'ok-12500')).valueOrNull!.rows,
      hasLength(1),
    );
    SharedOnlinePayment row(String reference) =>
        queue.rows.singleWhere((r) => r.reference == reference);

    final key = IdempotencyKey.generate();
    final ok = row('SIM-OK-12500-E2E');
    final confirmed = (await reviews.verifyOnlinePayment(
      ok,
      key: key,
    )).valueOrNull!;
    expect(confirmed.status, OnlinePaymentStatus.confirmed);
    expect(confirmed.receiptReference, isNotNull);
    expect(
      (await reviews.verifyOnlinePayment(
        ok,
        key: key,
      )).valueOrNull!.receiptReference,
      confirmed.receiptReference,
    );
    expect(
      (await reviews.verifyOnlinePayment(
        ok,
        key: IdempotencyKey.generate(),
      )).valueOrNull!.receiptReference,
      confirmed.receiptReference,
    );
    final invoices =
        (await admin.request(
              '/api/invoices',
              query: {'patientId': seeded['patient']},
            ))
            as List;
    Map<String, dynamic> invoice(String id) =>
        invoices.cast<Map<String, dynamic>>().singleWhere((i) => i['id'] == id);
    expect(invoice(paid['id'] as String)['status'], 'paid');
    expect(invoice(paid['id'] as String)['paidFils'], 12500);

    final rejected = (await reviews.verifyOnlinePayment(
      row('SIM-FAIL-E2E'),
      key: IdempotencyKey.generate(),
    )).valueOrNull!;
    expect(rejected.status, OnlinePaymentStatus.rejected);
    final outage = await reviews.verifyOnlinePayment(
      row('SIM-DOWN-E2E'),
      key: IdempotencyKey.generate(),
    );
    expect(outage.failureOrNull, isA<NetworkFailure>());
    expect(outage.failureOrNull!.message, contains('stays in To check'));
    expect(invoice(failing['id'] as String)['paidFils'], 0);
    expect(invoice(down['id'] as String)['paidFils'], 0);

    final remaining = (await reviews.onlinePayments()).valueOrNull!.rows;
    expect(remaining.single.reference, 'SIM-DOWN-E2E');
    expect(remaining.single.lastOutcome, 'unavailable');
    final history = (await reviews.onlinePayments(
      history: true,
    )).valueOrNull!.rows;
    expect(history.map((r) => r.status).toSet(), {
      OnlinePaymentStatus.confirmed,
      OnlinePaymentStatus.rejected,
    });
    expect(
      (await SharedAdminReviewRepository(
        patient,
      ).onlinePayments()).failureOrNull,
      isA<AccessDeniedFailure>(),
    );
  });
}
