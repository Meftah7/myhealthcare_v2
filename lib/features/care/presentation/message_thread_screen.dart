/// One patient <-> doctor conversation (P10-07). Shared by the patient's
/// "Ask your doctor" and the staff inbox — [viewerIsStaff] flips the sides.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/presentation/app_card.dart';
import '../../../core/presentation/feedback.dart';
import '../../../core/result.dart';
import '../../../domain/entities/entities.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/application/session.dart';
import '../application/care_providers.dart';
import 'conversation_view.dart';

class MessageThreadScreen extends ConsumerStatefulWidget {
  const MessageThreadScreen({
    required this.patientId,
    required this.staffId,
    required this.title,
    required this.viewerIsStaff,
    super.key,
  });

  final String patientId;
  final String staffId;
  final String title;
  final bool viewerIsStaff;

  @override
  ConsumerState<MessageThreadScreen> createState() =>
      _MessageThreadScreenState();
}

class _MessageThreadScreenState extends ConsumerState<MessageThreadScreen> {
  final _input = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_markRead()));
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _markRead() async {
    final result = await ref
        .read(messageActionsProvider)
        .markRead(
          patientId: widget.patientId,
          staffId: widget.staffId,
          readerIsStaff: widget.viewerIsStaff,
        );
    if (result case Err(:final failure) when mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            describeFailure(AppLocalizations.of(context)!, failure).message,
          ),
        ),
      );
    }
  }

  /// A clinician opening a colleague's thread they cover.
  bool get _covering =>
      widget.viewerIsStaff &&
      widget.staffId != ref.read(currentUserProvider)?.id;

  FutureProvider<List<CareMessage>> get _threadProvider => _covering
      ? coveredThreadProvider((
          patientId: widget.patientId,
          ownerId: widget.staffId,
        ))
      : widget.viewerIsStaff
      ? staffThreadProvider(widget.patientId)
      : patientThreadProvider(widget.staffId);

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final actions = ref.read(messageActionsProvider);
    final result = _covering
        ? await actions.sendAsCover(
            patientId: widget.patientId,
            ownerId: widget.staffId,
            body: text,
          )
        : await actions.sendAsCurrentUser(
            counterpartId: widget.viewerIsStaff
                ? widget.patientId
                : widget.staffId,
            body: text,
          );
    if (!mounted) return;
    setState(() => _sending = false);
    if (result.isOk) {
      _input.clear();
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.failureOrNull!.message)));
    }
  }

  /// A message from the other side that arrives while this conversation is
  /// open (the thread reloads live): bring it into view, and mark it read —
  /// it is on screen, so it must not count as unread.
  void _onThreadChanged(
    AsyncValue<List<CareMessage>>? previous,
    AsyncValue<List<CareMessage>> next,
  ) {
    final before = previous?.valueOrNull?.length ?? 0;
    final list = next.valueOrNull;
    if (list == null || list.length <= before) return;
    final unread = list.any(
      (m) => m.fromStaff != widget.viewerIsStaff && m.readAt == null,
    );
    if (unread) unawaited(_markRead());
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    ref.listen(_threadProvider, _onThreadChanged);
    final messages = ref.watch(_threadProvider);

    return ConversationView(
      title: widget.title,
      actions: [
        if (widget.viewerIsStaff)
          IconButton(
            tooltip: t.openPatientChartTooltip,
            icon: const Icon(Icons.folder_shared_outlined),
            onPressed: () =>
                context.go(AppRoutes.staffPatientChart(widget.patientId)),
          ),
      ],
      banner: widget.viewerIsStaff
          ? null
          : InlineBanner.info(t.messageResponseExpectation),
      messages: messages.whenData(
        (list) => [
          for (final message in list)
            (
              id: message.id,
              body: message.body,
              sentAt: message.sentAt,
              mine: message.fromStaff == widget.viewerIsStaff,
            ),
        ],
      ),
      emptyMessage: widget.viewerIsStaff
          ? t.noMessagesYet
          : t.sendNonUrgentQuestionMessage,
      onRetry: () => ref.invalidate(_threadProvider),
      controller: _input,
      sending: _sending,
      onSend: _send,
    );
  }
}
