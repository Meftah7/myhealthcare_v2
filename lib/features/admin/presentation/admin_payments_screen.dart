import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/shared_mode.dart';
import '../../../app/theme/theme.dart';
import '../../../core/data/contracts.dart';
import '../../../core/failures.dart';
import '../../../core/presentation/app_card.dart';
import '../../../core/presentation/app_scaffold.dart';
import '../../../core/presentation/feedback.dart';
import '../../../core/presentation/readable_label.dart';
import '../../../core/presentation/states.dart';
import '../../../core/result.dart';
import '../../../core/utils/format.dart';
import '../../../data/remote/shared_admin_reviews.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/enums.dart';
import '../../../l10n/app_localizations.dart';
import '../application/admin_providers.dart';
import 'admin_top_actions.dart';
import 'admin_workspace_shared.dart';

class AdminPaymentsScreen extends ConsumerStatefulWidget {
  const AdminPaymentsScreen({this.initialHistory = false, super.key});
  final bool initialHistory;

  @override
  ConsumerState<AdminPaymentsScreen> createState() =>
      _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends ConsumerState<AdminPaymentsScreen> {
  bool get _history => widget.initialHistory;
  String _query = '';
  bool _busy = false;

  String _status(BuildContext context, PaymentStatus value) => switch (value) {
    PaymentStatus.initiated => adminText(
      context,
      'Awaiting confirmation',
      'بانتظار التأكيد',
    ),
    PaymentStatus.authorized => adminText(context, 'Authorized', 'مصرح بها'),
    PaymentStatus.settled => adminText(context, 'Settled', 'تمت التسوية'),
    PaymentStatus.failed => adminText(context, 'Failed', 'فشلت'),
    PaymentStatus.voided => adminText(context, 'Voided', 'ملغاة'),
  };

  Future<void> _check(PaymentTransaction payment) async {
    if (_busy) return;
    setState(() => _busy = true);
    final result = await ref
        .read(adminActionsProvider)
        .reconcilePayments(
          transactionId: payment.id,
          invoiceId: payment.invoiceId,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    ref.invalidate(adminInvoiceTransactionsProvider);
    final t = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(switch (result) {
          Ok(value: 0) => adminText(
            context,
            'The gateway has no confirmed outcome yet. The payment will stay in To check.',
            'لم تؤكد بوابة الدفع النتيجة بعد. ستبقى الدفعة في قائمة التحقق.',
          ),
          Ok(:final value) => t.reconciledCount(value),
          Err(:final failure) => failure.message,
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String ar) => adminText(context, en, ar);
    final l10n = AppLocalizations.of(context)!;
    final shared = ref.watch(sharedModeProvider);
    final payments = ref.watch(adminInvoiceTransactionsProvider);
    final patients =
        ref.watch(adminPatientNamesProvider).valueOrNull ?? const {};
    return AppScaffold(
      title: l10n.paymentsTitle,
      actions: const [AdminTopActions()],
      onRefresh: () async => shared
          ? ref.invalidate(sharedOnlinePaymentsProvider)
          : ref.invalidate(adminInvoiceTransactionsProvider),
      children: [
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.xs,
          children: [
            ChoiceChip(
              selected: !_history,
              label: Text(t('To check', 'للتحقق')),
              onSelected: (_) =>
                  context.go('${AppRoutes.adminBilling}?view=to-check'),
            ),
            ChoiceChip(
              selected: _history,
              label: Text(t('History', 'السجل')),
              onSelected: (_) =>
                  context.go('${AppRoutes.adminBilling}?view=history'),
            ),
            TextButton.icon(
              onPressed: () =>
                  unawaited(context.push('${AppRoutes.adminBilling}/invoices')),
              icon: const Icon(Icons.receipt_outlined),
              label: ReadableLabel(t('Invoices', 'الفواتير')),
            ),
          ],
        ),
        const SizedBox(height: Space.sm),
        if (shared)
          _SharedPayments(key: ValueKey(_history), history: _history)
        else ...[
          TextField(
            onChanged: (query) =>
                setState(() => _query = query.trim().toLowerCase()),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: t(
                'Patient, invoice or payment reference',
                'المريض أو الفاتورة أو مرجع الدفع',
              ),
            ),
          ),
          const SizedBox(height: Space.sm),
          payments.when(
            loading: () => const SkeletonList(),
            error: (_, _) => ErrorStateView(
              message: t('Could not load payments.', 'تعذر تحميل المدفوعات.'),
              onRetry: () => ref.invalidate(adminInvoiceTransactionsProvider),
            ),
            data: (values) {
              final visible = values.where(
                (p) =>
                    p.isInFlight != _history &&
                    [
                      patients[p.patientId],
                      p.invoiceId,
                      p.requestReference,
                      p.providerReference,
                    ].nonNulls.any(
                      (value) => value.toLowerCase().contains(_query),
                    ),
              );
              if (visible.isEmpty) {
                return EmptyState(
                  icon: Icons.receipt_long_outlined,
                  message: _query.isNotEmpty
                      ? t(
                          'No payments match your search.',
                          'لا توجد مدفوعات مطابقة للبحث.',
                        )
                      : _history
                      ? l10n.noPaymentsYet
                      : t(
                          'No payments are awaiting confirmation.',
                          'لا توجد مدفوعات بانتظار التأكيد.',
                        ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final p in visible)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Space.sm),
                      child: AppCard(
                        onTap: () => unawaited(
                          _details(
                            p,
                            patients[p.patientId] ?? l10n.rolePatient,
                          ),
                        ),
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            patients[p.patientId] ?? l10n.rolePatient,
                          ),
                          subtitle: Text(
                            '${p.invoiceId} · ${fmtDateTime(p.createdAt)} · ${_status(context, p.status)}',
                          ),
                          trailing: Text('${p.amount.toStringAsFixed(3)} BHD'),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  Future<void> _details(PaymentTransaction payment, String patientName) async {
    final shouldCheck = await showDialog<bool>(
      context: context,
      builder: (dialog) => Consumer(
        builder: (context, ref, _) {
          String t(String en, String ar) => adminText(context, en, ar);
          final invoices = ref.watch(allInvoicesProvider(null));
          final invoice = invoices.valueOrNull
              ?.where((i) => i.id == payment.invoiceId)
              .firstOrNull;
          return AlertDialog(
            title: Text(patientName),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${t('Invoice', 'الفاتورة')} ${payment.invoiceId}'),
                  if (invoice != null) ...[
                    Text(
                      '${t('Invoice total', 'إجمالي الفاتورة')} ${invoice.totalAmount.toStringAsFixed(3)} BHD',
                    ),
                    if ((invoice.totalAmount - payment.amount).abs() >= 0.001)
                      Text(
                        '${t('Difference', 'الفرق')} ${(invoice.totalAmount - payment.amount).toStringAsFixed(3)} BHD',
                      ),
                  ],
                  Text(
                    '${t('Submitted amount', 'المبلغ المقدم')} ${payment.amount.toStringAsFixed(3)} BHD',
                  ),
                  Text(_status(context, payment.status)),
                  Text(
                    '${t('Reference', 'المرجع')} ${payment.providerReference ?? payment.requestReference}',
                  ),
                  if (payment.methodDescriptor case final method?) Text(method),
                  if (payment.settledAt case final at?) Text(fmtDateTime(at)),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: Text(MaterialLocalizations.of(context).closeButtonLabel),
              ),
              if (payment.isInFlight)
                FilledButton(
                  onPressed: _busy ? null : () => Navigator.pop(dialog, true),
                  child: Text(t('Confirm payment', 'تأكيد الدفع')),
                ),
            ],
          );
        },
      ),
    );
    if (shouldCheck == true && mounted) await _check(payment);
  }
}

/// Shared server: online payment submissions and what the payment provider
/// said about them. Confirming asks the provider; it never takes or records
/// money on its own (desk receipts stay under Invoices).
class _SharedPayments extends ConsumerStatefulWidget {
  const _SharedPayments({required this.history, super.key});

  final bool history;

  @override
  ConsumerState<_SharedPayments> createState() => _SharedPaymentsState();
}

class _SharedPaymentsState extends ConsumerState<_SharedPayments> {
  String _query = '';
  Timer? _debounce;
  final Set<String> _busy = {};

  /// One key per submission while the same confirmation is retried, so a
  /// retry after a lost response can never record a second payment.
  final Map<String, IdempotencyKey> _keys = {};

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  ({bool history, String query}) get _args =>
      (history: widget.history, query: _query);

  String _outcome(BuildContext context, SharedOnlinePayment p) {
    String t(String en, String ar) => adminText(context, en, ar);
    return switch ((p.status, p.lastOutcome)) {
      (OnlinePaymentStatus.confirmed, _) => t(
        'Confirmed by the provider',
        'أكدها مزود الدفع',
      ),
      (OnlinePaymentStatus.rejected, _) => t(
        'The provider reports it failed',
        'أفاد المزود بفشلها',
      ),
      (_, 'unavailable') => t(
        'Provider did not answer last time',
        'لم يستجب المزود في آخر محاولة',
      ),
      (_, 'inconclusive') => t(
        'Provider has no settled outcome yet',
        'لا توجد تسوية مؤكدة لدى المزود بعد',
      ),
      (_, 'amountMismatch') => t(
        'Provider settled a different amount',
        'سوّى المزود مبلغًا مختلفًا',
      ),
      (_, 'exceedsBalance') => t(
        'More than the balance now due',
        'أكثر من الرصيد المستحق حاليًا',
      ),
      _ => t('Awaiting confirmation', 'بانتظار التأكيد'),
    };
  }

  Future<void> _confirm(SharedOnlinePayment payment) async {
    if (_busy.contains(payment.id)) return;
    final key = _keys.putIfAbsent(payment.id, IdempotencyKey.generate);
    setState(() => _busy.add(payment.id));
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context)!;
    String t(String en, String ar) => adminText(context, en, ar);
    final result = await ref
        .read(sharedAdminReviewsProvider)
        .verifyOnlinePayment(payment, key: key);
    if (!mounted) return;
    setState(() => _busy.remove(payment.id));
    // A previous outcome with a Try again action would otherwise stay up.
    messenger.hideCurrentSnackBar();
    switch (result) {
      case Ok(:final value):
        _keys.remove(payment.id);
        messenger.showSnackBar(
          SnackBar(
            content: Text(switch ((value.status, value.lastOutcome)) {
              (OnlinePaymentStatus.confirmed, _) => t(
                'Payment confirmed by the provider. Receipt ${value.receiptReference}. The invoice balance is updated.',
                'أكد المزود الدفعة. الإيصال ${value.receiptReference}. تم تحديث رصيد الفاتورة.',
              ),
              (OnlinePaymentStatus.rejected, _) => t(
                'The provider reports this payment failed. The invoice is unchanged.',
                'أفاد المزود بفشل هذه الدفعة. لم تتغير الفاتورة.',
              ),
              (_, 'amountMismatch') => t(
                'The provider settled a different amount. Nothing was recorded; check with the patient.',
                'سوّى المزود مبلغًا مختلفًا. لم يُسجل شيء؛ تحقق مع المريض.',
              ),
              (_, 'exceedsBalance') => t(
                'The invoice no longer has this balance due. Nothing was recorded.',
                'لم يعد هذا الرصيد مستحقًا على الفاتورة. لم يُسجل شيء.',
              ),
              _ => t(
                'The provider has no settled outcome yet. Nothing was recorded; it stays in To check. Try again later.',
                'لا توجد تسوية مؤكدة لدى المزود بعد. لم يُسجل شيء وستبقى في قائمة التحقق. حاول لاحقًا.',
              ),
            }),
          ),
        );
      case Err(:final failure):
        final retryable = failure is NetworkFailure;
        if (!retryable) _keys.remove(payment.id);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              // The server says what stopped it (provider unavailable,
              // not configured); the generic "check your connection" text
              // would be wrong here.
              retryable
                  ? t(
                      failure.message,
                      'لم يصل رد مؤكد من مزود الدفع. لم يُسجل شيء، وستبقى الدفعة في قائمة التحقق. حاول مجددًا.',
                    )
                  : describeFailure(l10n, failure).message,
            ),
            // Long enough to read and retry, without following the
            // reviewer to other screens.
            persist: false,
            duration: const Duration(seconds: 10),
            action: retryable
                ? SnackBarAction(
                    label: l10n.tryAgain,
                    onPressed: () => unawaited(_confirm(payment)),
                  )
                : null,
          ),
        );
    }
    ref.invalidate(sharedOnlinePaymentsProvider);
  }

  Future<void> _details(
    SharedOnlinePayment p,
    OnlineVerification verification,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialog) {
        String t(String en, String ar) => adminText(dialog, en, ar);
        final canVerify = verification != OnlineVerification.notConfigured;
        return AlertDialog(
          title: Text(p.patientName),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${t('Invoice', 'الفاتورة')} ${p.invoiceId}'),
                if (p.invoiceDescription case final d?) Text(d),
                Text(
                  '${t('Invoice amount', 'مبلغ الفاتورة')} ${formatFils(p.invoiceAmountFils)}',
                ),
                Text(
                  '${t('Submitted amount', 'المبلغ المقدم')} ${formatFils(p.amountFils)}',
                ),
                if (p.differenceFils != 0)
                  Text(
                    '${t('Difference', 'الفرق')} ${formatFils(p.differenceFils)}',
                  ),
                Text(
                  '${t('Balance due now', 'الرصيد المستحق الآن')} ${formatFils(p.balanceFils)}',
                ),
                const SizedBox(height: Space.xs),
                Text('${t('Reference', 'المرجع')} ${p.reference}'),
                Text('${t('Provider', 'المزود')} ${p.provider}'),
                Text(
                  p.proof ??
                      t(
                        'Proof: no file attached. The provider\'s settlement record is the evidence.',
                        'الإثبات: لا يوجد ملف مرفق. سجل التسوية لدى المزود هو الدليل.',
                      ),
                ),
                if (p.receiptReference case final receipt?)
                  Text('${t('Receipt', 'الإيصال')} $receipt'),
                const SizedBox(height: Space.xs),
                Text(_outcome(dialog, p)),
                if (p.lastCheckedAt case final at?)
                  Text('${t('Last checked', 'آخر تحقق')} ${fmtDateTime(at)}'),
                if (p.decidedByName case final who?)
                  Text(
                    [
                      who,
                      if (p.decidedAt case final at?) fmtDateTime(at),
                    ].join(' · '),
                  ),
                if (p.isPending && !canVerify) ...[
                  const SizedBox(height: Space.xs),
                  Text(
                    t(
                      'Verification is not configured on this server, so this payment cannot be confirmed yet.',
                      'التحقق غير مُعد على هذا الخادم، لذا لا يمكن تأكيد هذه الدفعة بعد.',
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(MaterialLocalizations.of(dialog).closeButtonLabel),
            ),
            if (p.isPending)
              FilledButton(
                key: ValueKey('confirm-online-${p.id}'),
                onPressed: canVerify && !_busy.contains(p.id)
                    ? () => Navigator.pop(dialog, true)
                    : null,
                child: Text(t('Confirm payment', 'تأكيد الدفع')),
              ),
          ],
        );
      },
    );
    if (confirm == true && mounted) await _confirm(p);
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String ar) => adminText(context, en, ar);
    final l10n = AppLocalizations.of(context)!;
    final queue = ref.watch(sharedOnlinePaymentsProvider(_args));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('online-payment-search'),
          onChanged: (value) {
            _debounce?.cancel();
            _debounce = Timer(
              const Duration(milliseconds: 300),
              () => setState(() => _query = value.trim()),
            );
          },
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            labelText: t(
              'Patient, invoice or payment reference',
              'المريض أو الفاتورة أو مرجع الدفع',
            ),
          ),
        ),
        const SizedBox(height: Space.sm),
        queue.when(
          loading: () => const SkeletonList(),
          error: (error, _) => ErrorStateView(
            message: [
              t('Could not load payments.', 'تعذر تحميل المدفوعات.'),
              if (error is Failure) error.message,
            ].join(' '),
            onRetry: () => ref.invalidate(sharedOnlinePaymentsProvider),
          ),
          data: (data) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              switch (data.verification) {
                OnlineVerification.notConfigured => InlineBanner.info(
                  t(
                    'Online payment verification is not configured on this server. Submissions stay in To check. Record money taken at the desk from Invoices.',
                    'التحقق من المدفوعات الإلكترونية غير مُعد على هذا الخادم. تبقى الطلبات في قائمة التحقق. سجّل المبالغ المستلمة في الاستقبال من الفواتير.',
                  ),
                ),
                OnlineVerification.simulated => InlineBanner.info(
                  t(
                    'Simulated payment provider for synthetic testing. No real money moves.',
                    'مزود دفع محاكى للاختبار الاصطناعي. لا تنتقل أموال حقيقية.',
                  ),
                ),
                OnlineVerification.live => const SizedBox.shrink(),
              },
              const SizedBox(height: Space.sm),
              if (data.rows.isEmpty)
                EmptyState(
                  icon: Icons.receipt_long_outlined,
                  message: _query.isNotEmpty
                      ? t(
                          'No payments match your search.',
                          'لا توجد مدفوعات مطابقة للبحث.',
                        )
                      : widget.history
                      ? l10n.noPaymentsYet
                      : t(
                          'No payments are awaiting confirmation.',
                          'لا توجد مدفوعات بانتظار التأكيد.',
                        ),
                )
              else
                for (final p in data.rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Space.sm),
                    child: AppCard(
                      key: ValueKey('online-payment-${p.id}'),
                      onTap: () => unawaited(_details(p, data.verification)),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(p.patientName),
                        subtitle: Text(
                          [
                            p.reference,
                            fmtDateTime(p.decidedAt ?? p.submittedAt),
                            _outcome(context, p),
                          ].join(' · '),
                        ),
                        trailing: _busy.contains(p.id)
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(formatFils(p.amountFils)),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}
