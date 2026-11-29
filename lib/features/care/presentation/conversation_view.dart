import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme.dart';
import '../../../core/presentation/app_scaffold.dart';
import '../../../core/presentation/states.dart';
import '../../../core/utils/format.dart';
import '../../../l10n/app_localizations.dart';

typedef ConversationMessage = ({
  String id,
  String body,
  DateTime sentAt,
  bool mine,
});

/// Shared layout for patient care and staff team conversations.
class ConversationView extends StatefulWidget {
  const ConversationView({
    required this.title,
    required this.messages,
    required this.emptyMessage,
    required this.onRetry,
    required this.controller,
    required this.sending,
    required this.onSend,
    this.actions,
    this.banner,
    this.maxLength,
    this.onRefresh,
    super.key,
  });

  final String title;
  final List<Widget>? actions;
  final Widget? banner;
  final AsyncValue<List<ConversationMessage>> messages;
  final String emptyMessage;
  final VoidCallback onRetry;
  final TextEditingController controller;
  final bool sending;
  final VoidCallback? onSend;
  final int? maxLength;
  final Future<void> Function()? onRefresh;

  @override
  State<ConversationView> createState() => _ConversationViewState();
}

class _ConversationViewState extends State<ConversationView>
    with WidgetsBindingObserver {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollToLatest();
  }

  @override
  void didUpdateWidget(ConversationView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.messages.valueOrNull?.lastOrNull?.id !=
        widget.messages.valueOrNull?.lastOrNull?.id) {
      _scrollToLatest();
    }
  }

  @override
  void didChangeMetrics() {
    if (_scroll.hasClients && _scroll.position.extentAfter < Space.lg) {
      _scrollToLatest();
    }
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(end);
      } else {
        unawaited(
          _scroll.animateTo(end, duration: Motion.fast, curve: Motion.standard),
        );
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return AppScaffold(
      title: widget.title,
      actions: widget.actions,
      centerBody: false,
      body: Column(
        children: [
          if (widget.banner case final banner?)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.md,
                Space.sm,
                Space.md,
                0,
              ),
              child: banner,
            ),
          Expanded(
            child: widget.messages.when(
              skipLoadingOnReload: true,
              loading: () => const SkeletonList(),
              error: (e, _) => ErrorStateView(
                message: t.couldNotLoadConversation,
                onRetry: widget.onRetry,
              ),
              data: (list) {
                if (list.isEmpty) {
                  return EmptyState(
                    icon: Icons.chat_bubble_outline,
                    message: widget.emptyMessage,
                  );
                }
                final history = ListView.builder(
                  controller: _scroll,
                  physics: widget.onRefresh == null
                      ? null
                      : const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(Space.md),
                  itemCount: list.length,
                  itemBuilder: (context, i) => _Bubble(message: list[i]),
                );
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: Space.maxContentWidth,
                    ),
                    child: widget.onRefresh == null
                        ? history
                        : RefreshIndicator(
                            onRefresh: widget.onRefresh!,
                            child: history,
                          ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: Space.maxContentWidth,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.md,
                  vertical: Space.xs,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: widget.controller,
                        minLines: 1,
                        maxLines: 4,
                        maxLength: widget.maxLength,
                        buildCounter:
                            (
                              _, {
                              required currentLength,
                              required isFocused,
                              required maxLength,
                            }) => null,
                        textInputAction: TextInputAction.newline,
                        decoration: InputDecoration(
                          hintText: t.writeMessageHint,
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: Space.xs),
                    IconButton.filled(
                      tooltip: t.sendButton,
                      onPressed: widget.sending ? null : widget.onSend,
                      icon: widget.sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final ConversationMessage message;

  @override
  Widget build(BuildContext context) {
    final mine = message.mine;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Patient threads use the approved filled blue for the patient's own
    // messages; staff/admin threads keep their palette.
    final patient = theme.extension<PatientPalette>();
    final mineBg = patient?.action ?? scheme.primary;
    final mineFg = patient?.onAction ?? scheme.onPrimary;
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.only(bottom: Space.xs),
        padding: const EdgeInsets.symmetric(
          horizontal: Space.sm,
          vertical: Space.xs,
        ),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        decoration: BoxDecoration(
          color: mine ? mineBg : scheme.surfaceContainerHighest,
          borderRadius: BorderRadiusDirectional.only(
            topStart: const Radius.circular(16),
            topEnd: const Radius.circular(16),
            bottomStart: Radius.circular(mine ? 16 : 4),
            bottomEnd: Radius.circular(mine ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message.body,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: mine ? mineFg : scheme.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              fmtTimeAgo(message.sentAt),
              style: theme.textTheme.labelSmall?.copyWith(
                color: (mine ? mineFg : scheme.onSurfaceVariant).withValues(
                  alpha: 0.7,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
