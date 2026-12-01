/// The admin dashboard "Quick actions" — row tiles, the same shape the patient
/// and staff dashboards use.
///
/// The *operations* live here, grouped by who they touch: add a user or a
/// department, broadcast, answer feedback, raise an invoice, work home visits,
/// verify a document, re-seed.
/// The work queue and reports have their own rows on Home; configuration (AI
/// settings, AI activity, the audit log) lives in the Settings hub.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/theme.dart';
import '../../../core/di.dart';
import '../../../core/i18n/enum_labels.dart';
import '../../../core/presentation/app_card.dart';
import '../../../core/presentation/quick_actions.dart';
import '../../../core/presentation/confirm_dialog.dart';
import '../../../core/presentation/feedback.dart';
import '../../../core/presentation/states.dart';
import '../../../core/result.dart';
import '../../../core/utils/format.dart';
import '../../../domain/enums.dart';
import '../../../domain/repositories/notification_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../../care/application/care_providers.dart';
import '../application/admin_providers.dart';
import 'departments_screen.dart';
import 'user_management_screen.dart';
import 'verify_document_screen.dart';
import 'admin_workspace_screens.dart';
import '../../../data/repositories/admin_workspace.dart';
import '../../auth/application/session.dart';

class AdminQuickActions extends ConsumerWidget {
  const AdminQuickActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    // Unknown counts (loading/failed) show the plain label, not "0".
    final feedback = ref.watch(openFeedbackCountProvider).valueOrNull ?? 0;
    final homeVisits = ref.watch(openHomeVisitCountProvider) ?? 0;

    final actions = <_QuickAction>[
      _QuickAction(
        id: 'verify',
        icon: Icons.verified_outlined,
        label: t.verifyDocumentTitle,
        onTap: () => unawaited(openVerifyDocument(context)),
      ),
      _QuickAction(
        id: 'addUser',
        icon: Icons.person_add_alt,
        label: t.addUserAction,
        onTap: () => unawaited(_addUser(context, ref)),
      ),
      _QuickAction(
        id: 'broadcast',
        icon: Icons.campaign_outlined,
        label: t.broadcastAction,
        onTap: () => unawaited(showBroadcastSheet(context, ref)),
      ),
      _QuickAction(
        id: 'invoice',
        icon: Icons.request_quote_outlined,
        label: t.createInvoiceAction,
        onTap: () => unawaited(showCreateInvoiceSheet(context, ref)),
      ),
      _QuickAction(
        id: 'feedback',
        icon: Icons.forum_outlined,
        label: feedback == 0
            ? t.feedbackTitle
            : t.feedbackActionWithCount(feedback),
        onTap: () => unawaited(context.push(AppRoutes.adminFeedback)),
      ),
      _QuickAction(
        id: 'homeVisits',
        icon: Icons.add_home_outlined,
        label: homeVisits == 0
            ? t.homeVisitsAction
            : t.homeVisitsActionWithCount(homeVisits),
        onTap: () => unawaited(context.push(AppRoutes.adminHomeVisits)),
      ),
      _QuickAction(
        id: 'department',
        icon: Icons.apartment_outlined,
        label: t.newDepartmentAction,
        onTap: () => unawaited(showNewDepartmentDialog(context, ref)),
      ),
      if (ref.watch(appModeProvider).isDemo)
        _QuickAction(
          id: 'reset',
          icon: Icons.dataset_outlined,
          label: t.reseedDataAction,
          onTap: () => unawaited(_reseed(context, ref)),
        ),
    ];

    // Two tiles per row on a phone, three once there's room — the same shape
    // the patient and staff dashboards use.
    final key = 'actions:${ref.watch(currentUserProvider)!.id}';
    final config = ref.watch(adminConfigurationProvider(key));
    final visible = (config.valueOrNull?['visible'] as List?)?.cast<String>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (config.hasError)
          TextButton(
            onPressed: () => ref.invalidate(adminConfigurationProvider(key)),
            child: Text(
              adminText(
                context,
                'Retry action preferences',
                '\u0625\u0639\u0627\u062f\u0629 \u0645\u062d\u0627\u0648\u0644\u0629',
              ),
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            icon: const Icon(Icons.tune),
            label: Text(
              adminText(
                context,
                'Customize frequent actions',
                'تخصيص الإجراءات',
              ),
            ),
            onPressed: () => _customize(context, ref, actions, visible, key),
          ),
        ),
        LayoutBuilder(
          builder: (context, box) {
            // Two groups side by side when each still fits two tiles.
            final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
            final width = box.maxWidth >= 640 * scale
                ? (box.maxWidth - Space.md) / 2
                : box.maxWidth;
            return Wrap(
              spacing: Space.md,
              children: [
                for (final (title, ids) in [
                  (
                    adminText(context, 'People', 'الأشخاص'),
                    const ['addUser', 'department'],
                  ),
                  (
                    adminText(context, 'Messages', 'الرسائل'),
                    const ['broadcast', 'feedback'],
                  ),
                  (
                    adminText(context, 'Services', 'الخدمات'),
                    const ['invoice', 'homeVisits'],
                  ),
                  (
                    adminText(context, 'Records', 'السجلات'),
                    const ['verify', 'reset'],
                  ),
                ])
                  if ([
                        for (final id in ids)
                          for (final a in actions)
                            if (a.id == id &&
                                (visible == null || visible.contains(id)))
                              a,
                      ]
                      case final items when items.isNotEmpty)
                    SizedBox(
                      width: width,
                      child: _group(context, title, items),
                    ),
              ],
            );
          },
        ),
      ],
    );
  }

  /// A titled row of tiles.
  Widget _group(BuildContext context, String title, List<_QuickAction> items) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: Space.sm, bottom: Space.xs),
            child: Text(title, style: Theme.of(context).textTheme.labelLarge),
          ),
          QuickActionGrid(
            children: [for (final a in items) _QuickActionTile(action: a)],
          ),
        ],
      );

  Future<void> _addUser(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context)!;
    final role = await showModalBottomSheet<UserRole>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.lg,
                0,
                Space.lg,
                Space.sm,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  t.addAPersonTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            for (final (role, label, icon) in [
              (UserRole.patient, t.rolePatient, Icons.person_outline),
              (UserRole.staff, t.roleStaff, Icons.badge_outlined),
              (UserRole.admin, t.roleAdmin, Icons.shield_outlined),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(label),
                onTap: () => Navigator.of(context).pop(role),
              ),
            const SizedBox(height: Space.sm),
          ],
        ),
      ),
    );
    if (role != null && context.mounted) {
      await showAddUserSheet(context, ref, role);
    }
  }

  Future<void> _customize(
    BuildContext context,
    WidgetRef ref,
    List<_QuickAction> actions,
    List<String>? configured,
    String key,
  ) async {
    final selected = (configured ?? actions.map((a) => a.id).toList()).toSet();
    final save = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(adminText(c, 'Frequent actions', 'الإجراءات المتكررة')),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final a in actions)
                    CheckboxListTile(
                      value: selected.contains(a.id),
                      title: Text(a.label),
                      onChanged: (v) => set(() {
                        v == true ? selected.add(a.id) : selected.remove(a.id);
                      }),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text(adminText(c, 'Cancel', 'إلغاء')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(adminText(c, 'Save', 'حفظ')),
            ),
          ],
        ),
      ),
    );
    if (save != true) return;
    final r = await Result.guardAsync(
      () => ref.read(adminWorkspaceProvider).saveConfiguration(key, {
        'visible': selected.toList(),
      }),
    );
    if (!context.mounted) return;
    showMutationFeedback(context, r);
    if (r.isOk) ref.invalidate(adminConfigurationProvider(key));
  }

  Future<void> _reseed(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirm(
      context,
      title: t.reseedDemoDataConfirmTitle,
      message: t.reseedWipeWarningBody,
      confirmLabel: t.reseedAction,
      destructive: true,
    );
    if (!ok) return;
    messenger.showSnackBar(SnackBar(content: Text(t.reseedingEllipsis)));
    final r = await ref.read(seederProvider).reset();
    await ref.read(seederProvider).addDemoActivity();
    messenger
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            t.reseededFullSnackbar(r.patients, r.staff, r.appointments),
          ),
        ),
      );
  }
}

class _QuickAction {
  const _QuickAction({
    required this.icon,
    required this.id,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String id;
  final String label;
  final VoidCallback onTap;
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({required this.action});
  final _QuickAction action;
  @override
  Widget build(BuildContext context) => QuickActionTile(
    icon: action.icon,
    label: action.label,
    onTap: action.onTap,
  );
}

// --- broadcast composer -------------------------------------------------

Future<void> showBroadcastSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _BroadcastSheet(),
  );
}

class _BroadcastSheet extends ConsumerStatefulWidget {
  const _BroadcastSheet();

  @override
  ConsumerState<_BroadcastSheet> createState() => _BroadcastSheetState();
}

class _BroadcastSheetState extends ConsumerState<_BroadcastSheet> {
  NotificationAudience _audience = NotificationAudience.allPatients;
  NotificationCategory _category = NotificationCategory.system;
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  bool get _valid =>
      _title.text.trim().isNotEmpty && _body.text.trim().isNotEmpty;

  Future<void> _send() async {
    final t = AppLocalizations.of(context)!;
    setState(() => _busy = true);
    final result = await ref
        .read(adminActionsProvider)
        .broadcast(
          audience: _audience,
          category: _category,
          title: _title.text.trim(),
          body: _body.text.trim(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(switch (result) {
          Ok(:final value) => t.sentToCount(value),
          Err(:final failure) => describeFailure(
            AppLocalizations.of(context)!,
            failure,
          ).message,
        }),
      ),
    );
    if (result.isOk) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final insets = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(Space.lg, 0, Space.lg, Space.lg + insets),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t.broadcastNotificationTitle,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: Space.md),
            DropdownButtonFormField<NotificationAudience>(
              initialValue: _audience,
              decoration: InputDecoration(labelText: t.sendToLabel),
              items: [
                DropdownMenuItem(
                  value: NotificationAudience.allPatients,
                  child: Text(t.allPatientsOption),
                ),
                DropdownMenuItem(
                  value: NotificationAudience.allStaff,
                  child: Text(t.allStaffOption),
                ),
                DropdownMenuItem(
                  value: NotificationAudience.everyone,
                  child: Text(t.everyoneOption),
                ),
              ],
              onChanged: (v) => setState(() => _audience = v!),
            ),
            const SizedBox(height: Space.sm),
            DropdownButtonFormField<NotificationCategory>(
              initialValue: _category,
              decoration: InputDecoration(labelText: t.categoryLabel),
              items: [
                for (final c in NotificationCategory.values)
                  DropdownMenuItem(value: c, child: Text(c.label(context))),
              ],
              onChanged: (v) => setState(() => _category = v!),
            ),
            const SizedBox(height: Space.sm),
            TextField(
              controller: _title,
              decoration: InputDecoration(labelText: t.titleLabel),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: Space.sm),
            TextField(
              controller: _body,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: t.messageLabel,
                alignLabelWithHint: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: Space.lg),
            FilledButton.icon(
              onPressed: (_busy || !_valid) ? null : _send,
              icon: _busy
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_outlined),
              label: Text(t.sendButton),
            ),
          ],
        ),
      ),
    );
  }
}

// --- create invoice ---------------------------------------------------

Future<void> showCreateInvoiceSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _CreateInvoiceSheet(),
  );
}

class _CreateInvoiceSheet extends ConsumerStatefulWidget {
  const _CreateInvoiceSheet();

  @override
  ConsumerState<_CreateInvoiceSheet> createState() =>
      _CreateInvoiceSheetState();
}

class _CreateInvoiceSheetState extends ConsumerState<_CreateInvoiceSheet> {
  String? _patientId;
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  double? get _subtotal => double.tryParse(_amount.text.trim());
  bool get _valid => _patientId != null && (_subtotal ?? -1) >= 0;

  Future<void> _submit() async {
    final t = AppLocalizations.of(context)!;
    setState(() => _busy = true);
    final result = await ref
        .read(adminActionsProvider)
        .issueInvoice(
          patientId: _patientId!,
          subtotal: _subtotal!,
          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(switch (result) {
          Ok(:final value) => t.invoiceRaisedSnackbar(
            value.totalAmount.toStringAsFixed(3),
          ),
          Err(:final failure) => describeFailure(
            AppLocalizations.of(context)!,
            failure,
          ).message,
        }),
      ),
    );
    if (result.isOk) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final names = ref.watch(adminPatientNamesProvider);
    final insets = MediaQuery.viewInsetsOf(context).bottom;
    final subtotal = _subtotal;

    return Padding(
      padding: EdgeInsets.fromLTRB(Space.lg, 0, Space.lg, Space.lg + insets),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.createAnInvoiceTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: Space.md),
            names.when(
              loading: () => const LoadingSkeleton(height: 56),
              error: (e, _) => InlineBanner.error(t.couldNotLoadPatients),
              data: (map) {
                final entries = map.entries.toList()
                  ..sort((a, b) => a.value.compareTo(b.value));
                return DropdownMenu<String>(
                  expandedInsets: EdgeInsets.zero,
                  enableFilter: true,
                  requestFocusOnTap: true,
                  label: Text(t.rolePatient),
                  onSelected: (v) => setState(() => _patientId = v),
                  dropdownMenuEntries: [
                    for (final e in entries)
                      DropdownMenuEntry(value: e.key, label: e.value),
                  ],
                );
              },
            ),
            const SizedBox(height: Space.sm),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: t.amountBdBeforeTaxLabel,
                prefixText: 'BD ',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: Space.sm),
            TextField(
              controller: _notes,
              decoration: InputDecoration(
                labelText: t.whatIsThisForOptionalLabel,
              ),
            ),
            if (subtotal != null && subtotal >= 0) ...[
              const SizedBox(height: Space.sm),
              Text(
                t.taxTotalDueNote(
                  (subtotal * 1.10).toStringAsFixed(3),
                  fmtDate(DateTime.now().add(const Duration(days: 30))),
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: Space.lg),
            FilledButton(
              onPressed: (_busy || !_valid) ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(t.raiseInvoiceAction),
            ),
          ],
        ),
      ),
    );
  }
}
