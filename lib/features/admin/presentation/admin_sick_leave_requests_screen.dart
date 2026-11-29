/// Admin queue for sick leave doctors requested from a visit. Approving
/// makes it the patient's certificate (and tells them); rejecting needs a
/// reason, which the doctor is told. Until approved, the patient sees nothing.
///
/// On the shared server the queue is the clinic's issued sick-leave
/// certificates: the doctor signed and issued them and the patient already
/// has them. The administrator previews the issued PDF and confirms it or
/// returns it for correction; the issuer is told and corrects it through
/// the replacement flow. The server authorizes every read and decision.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/theme.dart';
import '../../../app/shared_mode.dart';
import '../../../core/di.dart';
import '../../../core/presentation/app_card.dart';
import '../../../core/presentation/app_scaffold.dart';
import '../../../core/presentation/feedback.dart';
import '../../../core/presentation/states.dart';
import '../../../core/data/contracts.dart';
import '../../../core/failures.dart';
import '../../../core/result.dart';
import '../../../data/remote/shared_admin_reviews.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/enums.dart';
import '../../../core/utils/format.dart';
import '../../../services/pdf/clinic_pdf.dart';
import '../../../services/pdf/reports.dart';
import '../../patient/presentation/document_download_button.dart';
import '../../../l10n/app_localizations.dart';
import '../application/admin_providers.dart';
import 'admin_request_tabs.dart';
import 'admin_workspace_shared.dart';
import 'admin_top_actions.dart';

class AdminSickLeaveRequestsScreen extends ConsumerStatefulWidget {
  const AdminSickLeaveRequestsScreen({super.key});

  @override
  ConsumerState<AdminSickLeaveRequestsScreen> createState() =>
      _AdminSickLeaveRequestsState();
}

class _AdminSickLeaveRequestsState
    extends ConsumerState<AdminSickLeaveRequestsScreen> {
  bool get _history =>
      GoRouterState.of(context).uri.queryParameters['view'] == 'history';
  String _query = '';

  @override
  Widget build(BuildContext context) {
    String t(String en, String ar) => adminText(context, en, ar);
    final strings = AppLocalizations.of(context)!;
    final provider = _history
        ? reviewedSickLeaveRequestsProvider
        : pendingSickLeaveRequestsProvider;
    final patients = {
      for (final patient
          in ref.watch(usersByRoleProvider(UserRole.patient)).valueOrNull ??
              const <User>[])
        patient.id: patient,
    };
    final doctors =
        ref.watch(referralRequesterNamesProvider).valueOrNull ?? const {};
    final admins = {
      if (_history)
        for (final admin
            in ref.watch(usersByRoleProvider(UserRole.admin)).valueOrNull ??
                const <User>[])
          admin.id: admin.fullName,
    };
    final shared = ref.watch(sharedModeProvider);
    return AppScaffold(
      title: strings.sickLeaveRequestsTitle,
      actions: const [AdminTopActions()],
      onRefresh: () async => shared
          ? ref.invalidate(sharedSickLeaveReviewsProvider)
          : ref.invalidate(provider),
      children: [
        AdminRequestTabs(
          sickLeave: true,
          history: _history,
          onHistoryChanged: (value) => context.go(
            '${AppRoutes.adminRequests}?type=sick-leave${value ? '&view=history' : ''}',
          ),
          onQueryChanged: (value) =>
              setState(() => _query = value.trim().toLowerCase()),
        ),
        if (shared)
          _SharedSickLeaveQueue(history: _history, query: _query)
        else
          ref
              .watch(provider)
              .when(
                loading: () => const SkeletonList(),
                error: (_, _) => ErrorStateView(
                  message: strings.couldNotLoadQueue,
                  onRetry: () => ref.invalidate(provider),
                ),
                data: (queue) {
                  final items = queue
                      .where(
                        (r) =>
                            _query.isEmpty ||
                            (patients[r.patientId]?.fullName
                                    .toLowerCase()
                                    .contains(_query) ??
                                false) ||
                            (patients[r.patientId]?.nationalId?.contains(
                                  _query,
                                ) ??
                                false),
                      )
                      .toList();
                  if (items.isEmpty) {
                    return EmptyState(
                      icon: Icons.medical_information_outlined,
                      message: _query.isNotEmpty
                          ? t(
                              'No requests match your search.',
                              'لا توجد طلبات مطابقة للبحث.',
                            )
                          : _history
                          ? t(
                              'No reviewed documents yet.',
                              'لا توجد مستندات تمت مراجعتها.',
                            )
                          : t(
                              'All sick-leave documents have been reviewed.',
                              'تمت مراجعة جميع مستندات الإجازات المرضية.',
                            ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final request in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Space.sm),
                          child: _RequestCard(
                            key: ValueKey(request.id),
                            request: request,
                            patientName:
                                patients[request.patientId]?.fullName ??
                                strings.rolePatient,
                            doctorName:
                                doctors[request.issuedByStaffId] ??
                                strings.aClinicianFallback,
                            reviewer: admins[request.reviewedByAdminId],
                          ),
                        ),
                    ],
                  );
                },
              ),
      ],
    );
  }
}

class _RequestCard extends ConsumerStatefulWidget {
  const _RequestCard({
    required this.request,
    required this.patientName,
    required this.doctorName,
    required this.reviewer,
    super.key,
  });

  final SickLeaveCertificate request;
  final String patientName;
  final String doctorName;
  final String? reviewer;

  @override
  ConsumerState<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends ConsumerState<_RequestCard> {
  bool _busy = false;

  Future<void> _run(
    Future<Result<Object?>> Function() action,
    String ok,
  ) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final t = AppLocalizations.of(context)!;
    final result = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (result) {
          Ok() => ok,
          Err(:final failure) => describeFailure(t, failure).message,
        }),
      ),
    );
    if (result.isOk) {
      ref
        ..invalidate(pendingSickLeaveRequestsProvider)
        ..invalidate(reviewedSickLeaveRequestsProvider);
    }
  }

  Future<void> _reject() async {
    final t = AppLocalizations.of(context)!;
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => const _RejectDialog(),
    );
    if (reason == null || reason.trim().isEmpty || !mounted) return;
    await _run(
      () => ref
          .read(adminSickLeaveActionsProvider)
          .reject(widget.request.id, reason: reason.trim()),
      t.sickLeaveRejectedSnackbar,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final df = MaterialLocalizations.of(context);
    final r = widget.request;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.patientName, style: theme.textTheme.titleMedium),
          const SizedBox(height: Space.xxs),
          Text(
            t.sickLeaveDates(
              df.formatMediumDate(r.fromDate),
              df.formatMediumDate(r.toDate),
              r.days,
            ),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: Space.xs),
          Text(r.diagnosis, style: theme.textTheme.bodyLarge),
          if (r.notes != null && r.notes!.isNotEmpty) ...[
            const SizedBox(height: Space.xxs),
            Text(
              r.notes!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: Space.xs),
          Text(
            t.sickLeaveRequestedBy(widget.doctorName),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(fmtDateTime(r.issuedAt)),
          if (r.reviewedAt case final reviewed?)
            Text(
              [
                r.isApproved
                    ? adminText(context, 'Confirmed', 'مؤكد')
                    : adminText(
                        context,
                        'Returned for correction',
                        'أعيد للتصحيح',
                      ),
                ?widget.reviewer,
                fmtDateTime(reviewed),
              ].join(' · '),
            ),
          if (r.decisionNote case final note?) Text(note),
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.xs,
            alignment: WrapAlignment.end,
            children: [
              DocumentDownloadButton(
                label: adminText(context, 'Preview PDF', 'معاينة ملف PDF'),
                filename: 'sick-leave-review.pdf',
                build: () async {
                  final certificate = switch (await ref
                      .read(sickLeaveRepositoryProvider)
                      .byId(r.id)) {
                    Ok(:final value) => value,
                    Err(:final failure) => throw failure,
                  };
                  return sickLeavePdf(
                    patient: PdfIdentity(
                      name: widget.patientName,
                      patientId: certificate.patientId,
                    ),
                    certificate: certificate,
                    issuingClinician: widget.doctorName,
                    arabic: t.localeName.startsWith('ar'),
                    reviewCopy: true,
                  );
                },
              ),
              if (r.status == SickLeaveStatus.requested)
                OutlinedButton.icon(
                  key: ValueKey('reject-sick-${r.id}'),
                  onPressed: _busy ? null : () => unawaited(_reject()),
                  icon: const Icon(Icons.block_outlined, size: 18),
                  label: Text(
                    adminText(
                      context,
                      'Return for correction',
                      'إعادة للتصحيح',
                    ),
                  ),
                ),
              if (r.status == SickLeaveStatus.requested)
                FilledButton.icon(
                  key: ValueKey('approve-sick-${r.id}'),
                  onPressed: _busy
                      ? null
                      : () => unawaited(
                          _run(
                            () => ref
                                .read(adminSickLeaveActionsProvider)
                                .approve(r.id),
                            t.sickLeaveApprovedSnackbar,
                          ),
                        ),
                  icon: const Icon(Icons.check, size: 18),
                  label: Text(
                    adminText(context, 'Confirm document', 'تأكيد المستند'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Asks why the sick leave isn't approved; the doctor is told this reason.
class _RejectDialog extends StatefulWidget {
  const _RejectDialog({this.title, this.hint, this.action});

  final String? title;
  final String? hint;
  final String? action;

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(widget.title ?? t.rejectSickLeaveTitle),
      content: TextField(
        controller: _reason,
        autofocus: true,
        minLines: 2,
        maxLines: 4,
        maxLength: 1000,
        decoration: InputDecoration(
          hintText: widget.hint ?? t.rejectReasonHint,
        ),
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: _reason.text.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop(_reason.text),
          child: Text(widget.action ?? t.rejectAction),
        ),
      ],
    );
  }
}

/// Shared server: the review queue, straight from the server.
class _SharedSickLeaveQueue extends ConsumerWidget {
  const _SharedSickLeaveQueue({required this.history, required this.query});

  final bool history;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String t(String en, String ar) => adminText(context, en, ar);
    final strings = AppLocalizations.of(context)!;
    final provider = sharedSickLeaveReviewsProvider(history);
    return ref
        .watch(provider)
        .when(
          loading: () => const SkeletonList(),
          error: (error, _) => ErrorStateView(
            message: [
              strings.couldNotLoadQueue,
              if (error is Failure) error.message,
            ].join(' '),
            onRetry: () => ref.invalidate(provider),
          ),
          data: (queue) {
            final items = [
              for (final review in queue)
                if (query.isEmpty ||
                    review.patientName.toLowerCase().contains(query) ||
                    review.issuerName.toLowerCase().contains(query))
                  review,
            ];
            if (items.isEmpty) {
              return EmptyState(
                icon: Icons.medical_information_outlined,
                message: query.isNotEmpty
                    ? t(
                        'No requests match your search.',
                        'لا توجد طلبات مطابقة للبحث.',
                      )
                    : history
                    ? t(
                        'No reviewed documents yet.',
                        'لا توجد مستندات تمت مراجعتها.',
                      )
                    : t(
                        'All sick-leave documents have been reviewed.',
                        'تمت مراجعة جميع مستندات الإجازات المرضية.',
                      ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final review in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Space.sm),
                    child: _SharedReviewCard(
                      key: ValueKey('shared-sick-${review.id}'),
                      review: review,
                    ),
                  ),
              ],
            );
          },
        );
  }
}

class _SharedReviewCard extends ConsumerStatefulWidget {
  const _SharedReviewCard({required this.review, super.key});

  final SharedSickLeaveReview review;

  @override
  ConsumerState<_SharedReviewCard> createState() => _SharedReviewCardState();
}

class _SharedReviewCardState extends ConsumerState<_SharedReviewCard> {
  bool _busy = false;

  /// Reused while the same decision is retried, so a retry after a lost
  /// response returns the recorded decision instead of deciding twice.
  IdempotencyKey? _key;
  String? _keyAction;

  Future<void> _decide({required bool confirm, String? reason}) async {
    if (_busy) return;
    final action = confirm ? 'confirm' : 'return:$reason';
    if (_keyAction != action) {
      _key = IdempotencyKey.generate();
      _keyAction = action;
    }
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final t = AppLocalizations.of(context)!;
    String tr(String en, String ar) => adminText(context, en, ar);
    final result = await ref
        .read(sharedAdminReviewsProvider)
        .decideSickLeave(
          widget.review,
          confirm: confirm,
          reason: reason,
          key: _key!,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    // A previous outcome with a Try again action would otherwise stay up.
    messenger.hideCurrentSnackBar();
    switch (result) {
      case Ok():
        _key = null;
        _keyAction = null;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              confirm
                  ? tr(
                      'Document confirmed. It stays with the patient as issued.',
                      'تم تأكيد المستند. يبقى لدى المريض كما صدر.',
                    )
                  : tr(
                      'Returned for correction. The issuing clinician has been told.',
                      'أعيد للتصحيح وأُبلغ الطبيب المصدر.',
                    ),
            ),
          ),
        );
        ref.invalidate(sharedSickLeaveReviewsProvider);
      case Err(:final failure):
        final retryable = failure is NetworkFailure;
        if (!retryable) {
          _key = null;
          _keyAction = null;
        }
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              retryable
                  ? tr(
                      failure.message,
                      'تعذر تأكيد حفظ القرار. لن يُسجل مرتين؛ حاول مجددًا.',
                    )
                  : describeFailure(t, failure).message,
            ),
            // Long enough to read and retry, without following the
            // reviewer to other screens.
            persist: false,
            duration: const Duration(seconds: 10),
            action: retryable
                ? SnackBarAction(
                    label: t.tryAgain,
                    onPressed: () =>
                        unawaited(_decide(confirm: confirm, reason: reason)),
                  )
                : null,
          ),
        );
        // Someone else decided it, or it changed: show the current state.
        if (failure is ConflictFailure) {
          ref.invalidate(sharedSickLeaveReviewsProvider);
        }
    }
  }

  Future<void> _return() async {
    String tr(String en, String ar) => adminText(context, en, ar);
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => _RejectDialog(
        title: tr('Return for correction?', 'إعادة للتصحيح؟'),
        hint: tr(
          'What needs correcting? The issuing clinician sees this.',
          'ما الذي يحتاج إلى تصحيح؟ سيرى الطبيب المصدر هذا السبب.',
        ),
        action: tr('Return', 'إعادة'),
      ),
    );
    if (reason == null || reason.trim().isEmpty || !mounted) return;
    await _decide(confirm: false, reason: reason.trim());
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    String tr(String en, String ar) => adminText(context, en, ar);
    final theme = Theme.of(context);
    final df = MaterialLocalizations.of(context);
    final r = widget.review;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final status = switch (r.status) {
      SharedReviewStatus.pending => tr('Awaiting review', 'بانتظار المراجعة'),
      SharedReviewStatus.confirmed => tr('Confirmed', 'مؤكد'),
      SharedReviewStatus.returned => tr(
        'Returned for correction',
        'أعيد للتصحيح',
      ),
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(r.patientName, style: theme.textTheme.titleMedium),
          const SizedBox(height: Space.xxs),
          Text(
            t.sickLeaveDates(
              df.formatMediumDate(r.startDate),
              df.formatMediumDate(r.endDate),
              r.days,
            ),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: Space.xs),
          Text(
            tr('Issued by ${r.issuerName}', 'أصدرها ${r.issuerName}'),
            style: muted,
          ),
          Text(
            tr(
              'Issued ${fmtDateTime(r.issuedAt)}',
              'تاريخ الإصدار ${fmtDateTime(r.issuedAt)}',
            ),
            style: muted,
          ),
          const SizedBox(height: Space.xs),
          Text(
            [
              status,
              ?r.reviewerName,
              if (r.reviewedAt case final at?) fmtDateTime(at),
            ].join(' · '),
            key: ValueKey('shared-sick-status-${r.id}'),
            style: theme.textTheme.labelLarge,
          ),
          if (r.reason case final reason?) Text(reason),
          if (r.validity != 'valid')
            Text(
              tr(
                'This document is no longer valid (${r.validity}).',
                'لم يعد هذا المستند ساريًا (${r.validity}).',
              ),
              style: muted,
            ),
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.xs,
            alignment: WrapAlignment.end,
            children: [
              if (r.validity == 'valid')
                DocumentDownloadButton(
                  key: ValueKey('preview-sick-${r.id}'),
                  label: tr('Preview PDF', 'معاينة ملف PDF'),
                  filename:
                      'sick-leave-${r.startDate.toIso8601String().substring(0, 10)}.pdf',
                  build: () =>
                      ref.read(sharedAdminReviewsProvider).sickLeavePdf(r.id),
                ),
              if (r.isPending)
                OutlinedButton.icon(
                  key: ValueKey('reject-sick-${r.id}'),
                  onPressed: _busy ? null : () => unawaited(_return()),
                  icon: const Icon(Icons.undo_outlined, size: 18),
                  label: Text(tr('Return for correction', 'إعادة للتصحيح')),
                ),
              if (r.isPending)
                FilledButton.icon(
                  key: ValueKey('approve-sick-${r.id}'),
                  onPressed: _busy
                      ? null
                      : () => unawaited(_decide(confirm: true)),
                  icon: _busy
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check, size: 18),
                  label: Text(tr('Confirm document', 'تأكيد المستند')),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
