library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/settings/ui_prefs.dart';
import '../../../app/theme/theme.dart';
import '../../../core/audio/app_sounds.dart';
import '../../../l10n/app_localizations.dart';

String _statusLabel(BuildContext context, AdminStatus status) {
  final t = AppLocalizations.of(context)!;
  return switch (status) {
    AdminStatus.available => t.adminStatusAvailable,
    AdminStatus.meeting => t.adminStatusMeeting,
    AdminStatus.away => t.adminStatusAway,
    AdminStatus.off => t.adminStatusOff,
  };
}

({Color color, IconData icon}) _meta(BuildContext context, AdminStatus status) {
  final scheme = Theme.of(context).colorScheme;
  final ramp = Theme.of(context).clinicalStatus;
  return switch (status) {
    AdminStatus.available => (
      color: ramp.riskLow.onContainer,
      icon: Icons.check_circle,
    ),
    AdminStatus.meeting => (
      color: ramp.riskHigh.onContainer,
      icon: Icons.do_not_disturb_on,
    ),
    AdminStatus.away => (
      color: ramp.riskMedium.onContainer,
      icon: Icons.coffee,
    ),
    AdminStatus.off => (
      color: scheme.onSurfaceVariant,
      icon: Icons.nightlight_round,
    ),
  };
}

class AdminStatusMenu extends ConsumerWidget {
  const AdminStatusMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final current = ref.watch(adminStatusProvider);
    final meta = _meta(context, current);
    final compact = MediaQuery.sizeOf(context).width < 600;

    return PopupMenuButton<AdminStatus>(
      tooltip: t.setYourAvailabilityTooltip,
      position: PopupMenuPosition.under,
      onSelected: (status) {
        unawaited(ref.read(adminStatusProvider.notifier).set(status));
        unawaited(
          ref.read(soundPlayerProvider).play(AppSound.forAdminStatus(status)),
        );
      },
      itemBuilder: (context) => [
        for (final status in AdminStatus.values)
          PopupMenuItem(
            value: status,
            child: Row(
              children: [
                Icon(
                  _meta(context, status).icon,
                  size: 18,
                  color: _meta(context, status).color,
                ),
                const SizedBox(width: Space.sm),
                Expanded(child: Text(_statusLabel(context, status))),
                if (status == current)
                  Icon(
                    Icons.check,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
              ],
            ),
          ),
      ],
      child: SizedBox(
        height: 48,
        child: Center(
          child: Container(
            width: compact ? 48 : null,
            height: 40,
            alignment: Alignment.center,
            constraints: const BoxConstraints(minWidth: 48, maxWidth: 156),
            padding: const EdgeInsets.symmetric(horizontal: Space.sm),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLowest,
              borderRadius: Radii.pill,
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(meta.icon, size: 15, color: meta.color),
                if (!compact) ...[
                  const SizedBox(width: Space.xs),
                  Flexible(
                    child: Text(
                      _statusLabel(context, current),
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium,
                    ),
                  ),
                ],
                if (!compact)
                  Icon(
                    Icons.arrow_drop_down,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
