// The shared-server admin review journeys through the app's own router and
// screens: Home counts → Requests → Sick leave (preview failure and retry,
// confirm, return with a reason, History) and Home → Payments → To check
// (provider not configured, simulated confirmation, History). The server is
// faked here; the real server is exercised by
// test/shared/shared_admin_reviews_e2e_test.dart.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/app/router.dart';
import 'package:myhealthcare/app/shared_mode.dart';
import 'package:myhealthcare/core/data/contracts.dart';
import 'package:myhealthcare/core/failures.dart';
import 'package:myhealthcare/core/result.dart';
import 'package:myhealthcare/data/remote/shared_admin_reviews.dart';
import 'package:myhealthcare/data/remote/shared_client.dart';
import 'package:myhealthcare/features/admin/application/admin_providers.dart';
import 'package:myhealthcare/features/patient/presentation/document_download_button.dart';
import 'package:myhealthcare/features/workspace/workspace_repository.dart';

import '../support/sessions.dart';

SharedSickLeaveReview _review(
  String id,
  String patient, {
  SharedReviewStatus status = SharedReviewStatus.pending,
  String? reason,
}) => SharedSickLeaveReview(
  id: id,
  patientId: 'p-$id',
  patientName: patient,
  issuerName: 'Synthetic Issuing Doctor',
  issuedAt: DateTime(2026, 11, 20, 9, 30),
  startDate: DateTime(2026, 11, 20),
  endDate: DateTime(2026, 11, 22),
  version: 1,
  status: status,
  reviewerName: status == SharedReviewStatus.pending
      ? null
      : 'Synthetic Reviewer',
  reviewedAt: status == SharedReviewStatus.pending
      ? null
      : DateTime(2026, 11, 21, 10),
  reason: reason,
);

SharedOnlinePayment _payment({
  OnlinePaymentStatus status = OnlinePaymentStatus.pending,
  String? receipt,
}) => SharedOnlinePayment(
  id: 'online-1',
  invoiceId: 'invoice-synthetic-1',
  invoiceDescription: 'Synthetic consultation',
  patientId: 'patient-1',
  patientName: 'Synthetic Payment Patient',
  invoiceAmountFils: 25000,
  invoicePaidFils: receipt == null ? 0 : 25000,
  amountFils: 20000,
  provider: 'simulated',
  reference: 'SIM-OK-20000-UI',
  status: status,
  submittedAt: DateTime(2026, 11, 22, 8),
  version: 1,
  receiptReference: receipt,
  decidedByName: receipt == null ? null : 'Synthetic Reviewer',
  decidedAt: receipt == null ? null : DateTime(2026, 11, 22, 9),
);

class _FakeReviews implements SharedAdminReviewRepository {
  final pending = [
    _review('a', 'Synthetic Patient Alpha'),
    _review('b', 'Synthetic Patient Beta'),
  ];
  final reviewed = <SharedSickLeaveReview>[];
  final decisions = <(String, bool, String?)>[];
  Object? pdfError;
  int pdfCalls = 0;
  OnlineVerification verification = OnlineVerification.simulated;
  final payments = [_payment()];
  final paymentHistory = <SharedOnlinePayment>[];
  final verifyKeys = <String>[];
  Failure? verifyError;

  @override
  SharedClient get client => throw UnimplementedError();

  @override
  Future<Result<List<SharedSickLeaveReview>>> sickLeaveReviews({
    bool history = false,
  }) async => Ok(List.of(history ? reviewed : pending));

  @override
  Future<Uint8List> sickLeavePdf(String documentId) async {
    pdfCalls++;
    if (pdfError case final error?) throw error;
    return Uint8List.fromList(utf8.encode('%PDF-1.4'));
  }

  @override
  Future<Result<SharedSickLeaveReview>> decideSickLeave(
    SharedSickLeaveReview review, {
    required bool confirm,
    required IdempotencyKey key,
    String? reason,
  }) async {
    decisions.add((review.id, confirm, reason));
    pending.removeWhere((r) => r.id == review.id);
    final done = _review(
      review.id,
      review.patientName,
      status: confirm
          ? SharedReviewStatus.confirmed
          : SharedReviewStatus.returned,
      reason: reason,
    );
    reviewed.insert(0, done);
    return Ok(done);
  }

  @override
  Future<Result<SharedOnlinePaymentQueue>> onlinePayments({
    bool history = false,
    String query = '',
  }) async => Ok(
    SharedOnlinePaymentQueue(
      verification: verification,
      rows: List.of(history ? paymentHistory : payments),
    ),
  );

  @override
  Future<Result<SharedOnlinePayment>> verifyOnlinePayment(
    SharedOnlinePayment payment, {
    required IdempotencyKey key,
  }) async {
    verifyKeys.add(key.value);
    if (verifyError case final error?) {
      verifyError = null;
      return Err(error);
    }
    payments.clear();
    final done = _payment(
      status: OnlinePaymentStatus.confirmed,
      receipt: 'receipt-synthetic-1',
    );
    paymentHistory.add(done);
    return Ok(done);
  }
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 15; i++) {
    await t.pump(const Duration(milliseconds: 80));
  }
}

Future<(ProviderContainer, _FakeReviews)> _app(
  WidgetTester t,
  String locale,
) async {
  t.view.physicalSize = const Size(360, 780);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final fake = _FakeReviews();
  final (root, _) = await seededContainer(
    prefs: {'ui.hasSeenOnboarding': true, 'ui.locale': locale},
    overrides: [
      sharedAdminReviewsProvider.overrideWithValue(fake),
      // The admin screens see the shared server; the seeded local session
      // stands in for the signed-in shared administrator.
      sharedModeProvider.overrideWithValue(true),
      // No 30-second shared refresh timer in a fake-time widget test.
      workspaceChangesProvider.overrideWith((ref) => Stream.value(0)),
    ],
  );
  await signInAs(root, 'admin@myhealth.demo');
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: root,
      child: MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 780),
          textScaler: TextScaler.linear(1.6),
        ),
        child: const MyHealthCareApp(),
      ),
    ),
  );
  await _settle(t);
  root.read(routerProvider).go(AppRoutes.adminDashboard);
  await _settle(t);
  return (root, fake);
}

/// Scrolls [finder] clear of the bottom navigation bar, then taps it.
Future<void> _tap(WidgetTester t, Finder finder) async {
  await Scrollable.ensureVisible(t.element(finder), alignment: 0.3);
  await t.pump(const Duration(milliseconds: 100));
  await t.tap(finder);
}

/// The Home list builds lazily and the number cards come first.
Future<void> _reveal(WidgetTester t, String label) async {
  await t.scrollUntilVisible(
    find.text(label),
    200,
    scrollable: find
        .descendant(
          of: find.byType(ListView).first,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await _settle(t);
}

Finder _countFor(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(ListTile)),
  matching: find.byType(Text),
);

void main() {
  // Real fonts, so enlarged English and Arabic text is measured faithfully.
  setUpAll(() async {
    for (final (family, path) in [
      ('Inter', 'assets/fonts/static/Inter-Regular.ttf'),
      ('Inter', 'assets/fonts/static/Inter-SemiBold.ttf'),
      ('Lexend', 'assets/fonts/static/Lexend-Medium.ttf'),
      ('Lexend', 'assets/fonts/static/Lexend-SemiBold.ttf'),
      ('NotoNaskhArabic', 'assets/fonts/NotoNaskhArabic.ttf'),
    ]) {
      await ui.loadFontFromList(
        await File(path).readAsBytes(),
        fontFamily: family,
      );
    }
  });
  for (final locale in ['en', 'ar']) {
    final ar = locale == 'ar';
    String tr(String en, String arabic) => ar ? arabic : en;

    testWidgets('$locale shared sick-leave review from the Home queue', (
      t,
    ) async {
      final (root, fake) = await _app(t, locale);
      final homeLabel = tr(
        'Sick leaves to review',
        'الإجازات المرضية للمراجعة',
      );
      await _reveal(t, homeLabel);
      final count = MaterialLocalizations.of(
        t.element(find.text(homeLabel)),
      ).formatDecimal(2);
      expect(_countFor(homeLabel), findsWidgets);
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text(homeLabel),
            matching: find.byType(ListTile),
          ),
          matching: find.text(count),
        ),
        findsOneWidget,
      );
      await _tap(t, find.text(homeLabel));
      await _settle(t);
      expect(
        root.read(routerProvider).routeInformationProvider.value.uri.toString(),
        AppRoutes.adminSickLeaveRequests,
      );
      expect(find.text('Synthetic Patient Alpha'), findsOneWidget);
      expect(find.textContaining('Synthetic Issuing Doctor'), findsNWidgets(2));

      // Preview fails: the reason is shown with a retry, and the request and
      // its decision controls stay.
      fake.pdfError = const NetworkFailure(
        'The PDF could not be rendered. Try again.',
      );
      await _tap(t, find.byKey(const ValueKey('preview-sick-a')));
      await _settle(t);
      expect(
        find.text('The PDF could not be rendered. Try again.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('approve-sick-a')), findsOneWidget);
      fake.pdfError = null;
      await t.tap(find.byType(SnackBarAction));
      await _settle(t);
      expect(fake.pdfCalls, 2);
      // The preview opened over the queue; going back returns to it.
      expect(find.byType(DocumentPreviewScreen), findsOneWidget);
      Navigator.of(t.element(find.byType(DocumentPreviewScreen))).pop();
      await _settle(t);
      expect(find.byKey(const ValueKey('approve-sick-a')), findsOneWidget);

      await _tap(t, find.byKey(const ValueKey('approve-sick-a')));
      await _settle(t);
      expect(fake.decisions.single, ('a', true, null));
      expect(find.text('Synthetic Patient Alpha'), findsNothing);

      // Return needs a reason before it can be sent.
      await _tap(t, find.byKey(const ValueKey('reject-sick-b')));
      await _settle(t);
      final send = find.widgetWithText(FilledButton, tr('Return', 'إعادة'));
      expect(t.widget<FilledButton>(send).onPressed, isNull);
      await t.enterText(find.byType(TextField).last, 'Wrong end date.');
      await t.pump();
      await t.tap(send);
      await _settle(t);
      expect(fake.decisions.last, ('b', false, 'Wrong end date.'));

      root
          .read(routerProvider)
          .go('${AppRoutes.adminRequests}?type=sick-leave&view=history');
      await _settle(t);
      expect(find.text('Wrong end date.'), findsOneWidget);
      expect(find.textContaining('Synthetic Reviewer'), findsNWidgets(2));

      root.read(routerProvider).go(AppRoutes.adminDashboard);
      await _settle(t);
      await _reveal(t, homeLabel);
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text(homeLabel),
            matching: find.byType(ListTile),
          ),
          matching: find.text(
            MaterialLocalizations.of(
              t.element(find.text(homeLabel)),
            ).formatDecimal(0),
          ),
        ),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
    });

    testWidgets('$locale shared payments: honest when unconfigured, '
        'confirmed through the provider when available', (t) async {
      final (root, fake) = await _app(t, locale);
      fake.verification = OnlineVerification.notConfigured;
      root.invalidate(sharedOnlinePaymentsProvider);
      final homeLabel = tr('Payments to check', 'المدفوعات للتحقق');
      await _settle(t);
      await _reveal(t, homeLabel);
      await _tap(t, find.text(homeLabel));
      await _settle(t);
      expect(
        find.textContaining(
          tr(
            'Online payment verification is not configured',
            'التحقق من المدفوعات الإلكترونية غير مُعد',
          ),
        ),
        findsOneWidget,
      );
      await _tap(t, find.byKey(const ValueKey('online-payment-online-1')));
      await _settle(t);
      expect(find.textContaining('25.000 BHD'), findsNWidgets(2));
      expect(find.textContaining('20.000 BHD'), findsWidgets);
      expect(find.textContaining(RegExp(r'(^|\s)5\.000 BHD')), findsOneWidget);
      expect(find.textContaining('SIM-OK-20000-UI'), findsWidgets);
      final confirm = find.byKey(const ValueKey('confirm-online-online-1'));
      expect(t.widget<FilledButton>(confirm).onPressed, isNull);
      await t.tap(
        find.text(
          MaterialLocalizations.of(t.element(confirm)).closeButtonLabel,
        ),
      );
      await _settle(t);

      fake.verification = OnlineVerification.simulated;
      root.invalidate(sharedOnlinePaymentsProvider);
      await _settle(t);
      expect(
        find.textContaining(tr('No real money moves', 'لا تنتقل أموال حقيقية')),
        findsOneWidget,
      );
      await _tap(t, find.byKey(const ValueKey('online-payment-online-1')));
      await _settle(t);
      // The provider does not answer: the server's explanation is shown
      // (not "check your connection") and Try again reuses the same key.
      fake.verifyError = const NetworkFailure(
        'The payment provider did not answer. Nothing was recorded and the submission stays in To check. Try again.',
      );
      await t.tap(find.byKey(const ValueKey('confirm-online-online-1')));
      await _settle(t);
      expect(
        find.textContaining(
          tr(
            'The payment provider did not answer',
            'لم يصل رد مؤكد من مزود الدفع',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('online-payment-online-1')),
        findsOneWidget,
      );
      await t.tap(find.byType(SnackBarAction));
      await _settle(t);
      expect(fake.verifyKeys, hasLength(2));
      expect(fake.verifyKeys.toSet(), hasLength(1));
      expect(find.textContaining('receipt-synthetic-1'), findsOneWidget);
      expect(
        find.textContaining(
          tr(
            'The payment provider did not answer',
            'لم يصل رد مؤكد من مزود الدفع',
          ),
        ),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('online-payment-online-1')),
        findsNothing,
      );
      root.read(routerProvider).go('${AppRoutes.adminBilling}?view=history');
      await _settle(t);
      expect(
        find.byKey(const ValueKey('online-payment-online-1')),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
    });
  }
}
