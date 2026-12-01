/// Front desk: the issued documents still waiting for the administrative copy
/// check. Each has a context menu (the ⋮ button, a right-click or a long
/// press); confirming still goes through the identity check.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shared_mode.dart';
import '../../../app/theme/theme.dart';
import '../../../core/di.dart';
import '../../../core/presentation/readable_label.dart';
import '../../../core/result.dart';
import '../../../core/ui/patient/patient_components.dart';
import '../../../core/utils/format.dart';
import '../../../domain/documents/document_rules.dart';
import '../../../domain/repositories/document_service.dart';
import '../../tasks/presentation/task_detail_screen.dart' show workText;
import '../../workforce/workforce_repository.dart';
import 'role_workspaces.dart' show ConfirmCopySheet, staffFailureText;

/// A waiting document, with the names staff read.
typedef DeskPendingCopy = ({
  IssuedDocument document,
  String patientName,
  String? nationalId,
});

final deskPendingCopiesProvider =
    FutureProvider.autoDispose<List<DeskPendingCopy>>((ref) async {
      final documents = switch (await ref
          .watch(documentServiceProvider)
          .pendingDeskCopies()) {
        Ok(:final value) => value,
        Err(:final failure) => throw failure,
      };
      final patients = ref.watch(patientRepositoryProvider);
      final out = <DeskPendingCopy>[];
      for (final d in documents) {
        final user = (await patients.byId(d.patientId)).valueOrNull?.user;
        out.add((
          document: d,
          patientName: user?.fullName ?? '',
          nationalId: user?.nationalId,
        ));
      }
      return out;
    });

enum _CopyAction { confirm, copyReference }

class DeskPendingCopiesSheet extends ConsumerStatefulWidget {
  const DeskPendingCopiesSheet({super.key});

  @override
  ConsumerState<DeskPendingCopiesSheet> createState() => _PendingCopiesState();
}

class _PendingCopiesState extends ConsumerState<DeskPendingCopiesSheet> {
  @override
  void initState() {
    super.initState();
    // Otherwise a right-click opens the browser's menu over ours.
    if (kIsWeb) unawaited(BrowserContextMenu.disableContextMenu());
  }

  @override
  void dispose() {
    if (kIsWeb) unawaited(BrowserContextMenu.enableContextMenu());
    super.dispose();
  }

  Future<void> _check([String? reference]) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ConfirmCopySheet(reference: reference),
    );
    if (!mounted) return;
    ref
      ..invalidate(deskPendingCopiesProvider)
      ..invalidate(workforceDataProvider('home'));
  }

  Future<void> _run(_CopyAction action, IssuedDocument d) async {
    switch (action) {
      case _CopyAction.confirm:
        await _check(d.verificationCode);
      case _CopyAction.copyReference:
        final messenger = ScaffoldMessenger.of(context);
        final copied = workText(context, 'Reference copied.', 'تم نسخ المرجع.');
        await Clipboard.setData(ClipboardData(text: d.verificationCode));
        messenger.showSnackBar(SnackBar(content: Text(copied)));
    }
  }

  List<PopupMenuEntry<_CopyAction>> _menu(
    BuildContext context,
    IssuedDocument d,
  ) => [
    PopupMenuItem(
      value: _CopyAction.confirm,
      enabled: d.renderStatus == DocumentRenderStatus.ready,
      child: Text(workText(context, 'Confirm copy', 'تأكيد النسخة')),
    ),
    PopupMenuItem(
      value: _CopyAction.copyReference,
      child: Text(workText(context, 'Copy reference', 'نسخ المرجع')),
    ),
  ];

  Future<void> _menuAt(Offset position, IssuedDocument d) async {
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final action = await showMenu<_CopyAction>(
      context: context,
      position: RelativeRect.fromRect(
        position & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: _menu(context, d),
    );
    if (action != null && mounted) await _run(action, d);
  }

  @override
  Widget build(BuildContext context) {
    // The shared server has no list yet: check by reference there.
    if (ref.watch(sharedModeProvider)) return const ConfirmCopySheet();
    String t(String en, String ar) => workText(context, en, ar);
    final theme = Theme.of(context);
    final pending = ref.watch(deskPendingCopiesProvider);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('Documents to confirm', 'مستندات للتأكيد'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: Space.xxs),
            Text(
              t(
                'Administrative check of an issued copy. Not a clinical signature.',
                'تحقق إداري من نسخة صادرة. ليس توقيعًا سريريًا.',
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: PatientPalette.of(context).textMuted,
              ),
            ),
            const SizedBox(height: Space.sm),
            Flexible(
              child: SingleChildScrollView(
                child: pending.when(
                  loading: () =>
                      const PatientStateView(kind: PatientStateKind.loading),
                  error: (e, _) => PatientStateView(
                    kind: PatientStateKind.error,
                    message: staffFailureText(e),
                    actionLabel: t('Retry', 'إعادة المحاولة'),
                    onAction: () => ref.invalidate(deskPendingCopiesProvider),
                  ),
                  data: (list) => list.isEmpty
                      ? PatientStateView(
                          kind: PatientStateKind.empty,
                          message: t(
                            'No documents are waiting for confirmation.',
                            'لا توجد مستندات بانتظار التأكيد.',
                          ),
                        )
                      : Column(
                          children: [
                            for (final item in list)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: Space.xs,
                                ),
                                child: _row(context, item),
                              ),
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(height: Space.xs),
            TextButton.icon(
              key: const ValueKey('desk-copy-by-reference'),
              onPressed: () => unawaited(_check()),
              icon: const Icon(Icons.qr_code_scanner),
              label: Text(t('Check by reference', 'فحص بالمرجع')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, DeskPendingCopy item) {
    String t(String en, String ar) => workText(context, en, ar);
    final theme = Theme.of(context);
    final d = item.document;
    final ready = d.renderStatus == DocumentRenderStatus.ready;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: PatientPalette.of(context).textMuted,
    );
    return GestureDetector(
      key: ValueKey('desk-copy-${d.id}'),
      onSecondaryTapUp: (tap) => unawaited(_menuAt(tap.globalPosition, d)),
      onLongPressStart: (press) => unawaited(_menuAt(press.globalPosition, d)),
      child: SurfaceCard(
        onTap: ready ? () => unawaited(_check(d.verificationCode)) : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const IconTile(icon: Icons.description_outlined),
            const SizedBox(width: Space.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ReadableLabel(
                    DocumentRules.title(
                      d.documentType,
                      arabic:
                          Localizations.localeOf(context).languageCode == 'ar',
                    ),
                    style: theme.textTheme.titleSmall,
                  ),
                  ReadableLabel(
                    [
                      item.patientName,
                      if (item.nationalId != null)
                        '${t('CPR', 'الرقم الشخصي')} ${item.nationalId}',
                    ].join(' · '),
                  ),
                  ReadableLabel(
                    [
                      if (d.issuedAt != null)
                        '${t('Issued', 'صدر')} ${fmtDate(d.issuedAt!)}',
                      d.verificationCode,
                    ].join(' · '),
                    style: muted,
                  ),
                  if (!ready)
                    ReadableLabel(
                      t('Copy not ready yet', 'النسخة غير جاهزة بعد'),
                      style: muted,
                    ),
                ],
              ),
            ),
            PopupMenuButton<_CopyAction>(
              key: ValueKey('desk-copy-menu-${d.id}'),
              tooltip: t('Options', 'خيارات'),
              onSelected: (action) => unawaited(_run(action, d)),
              itemBuilder: (context) => _menu(context, d),
            ),
          ],
        ),
      ),
    );
  }
}
