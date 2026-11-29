/// Shared thread-list row + list for "Ask your doctor" (patient) and the
/// staff inbox (P10-07).
library;

import 'package:flutter/material.dart';

import '../../../app/theme/theme.dart';
import '../../../core/presentation/app_card.dart';
import '../../../core/presentation/readable_label.dart';
import '../../../core/utils/format.dart';
import '../../../domain/entities/entities.dart';
import '../../../l10n/app_localizations.dart';

class ThreadTile extends StatelessWidget {
  const ThreadTile({
    required this.thread,
    required this.viewerIsStaff,
    required this.onTap,
    super.key,
  });

  final CareThread thread;
  final bool viewerIsStaff;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final last = thread.lastMessage;
    return ConversationTile(
      name: thread.counterpartName,
      preview: last.body,
      at: last.sentAt,
      mine: last.fromStaff == viewerIsStaff,
      unread: viewerIsStaff ? thread.unreadForStaff : thread.unreadForPatient,
      onTap: onTap,
    );
  }
}

class ConversationTile extends StatelessWidget {
  const ConversationTile({
    required this.name,
    required this.preview,
    required this.at,
    required this.unread,
    required this.onTap,
    this.mine = false,
    super.key,
  });

  final String name;
  final String? preview;
  final DateTime? at;
  final int unread;
  final VoidCallback onTap;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final strings = AppLocalizations.of(context)!;
    final prefix = mine ? strings.youPrefix : '';

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Space.md),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: scheme.primaryContainer,
            child: Text(
              _initials(name),
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ReadableLabel(name, style: theme.textTheme.titleSmall),
                    if (at != null)
                      Text(
                        fmtTimeAgo(at!),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$prefix${preview ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (unread > 0) ...[
                      const SizedBox(width: Space.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: Radii.pill,
                        ),
                        child: Text(
                          '$unread',
                          semanticsLabel: '$unread ${strings.recordsUnread}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onPrimary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _initials(String name) {
    // Strips either honorific `clinicianName()` can produce (format.dart) —
    // "Dr " in English, "د. " in Arabic — so the avatar still initials the
    // actual name underneath rather than the honorific.
    final parts = name
        .replaceFirst(RegExp('^(Dr |د\\. )'), '')
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }
}

class ConversationList extends StatelessWidget {
  const ConversationList({
    required this.onRefresh,
    required this.items,
    this.controls = const [],
    this.status,
    super.key,
  });

  final Future<void> Function() onRefresh;
  final List<Widget> items;
  final List<Widget> controls;
  final Widget? status;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: Space.maxContentWidth),
      child: RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            Space.md,
            Space.md,
            Space.md,
            Space.xxl,
          ),
          children: [
            ...controls,
            ?status,
            for (final (i, item) in items.indexed) ...[
              if (i > 0) const SizedBox(height: Space.sm),
              item,
            ],
          ],
        ),
      ),
    ),
  );
}
