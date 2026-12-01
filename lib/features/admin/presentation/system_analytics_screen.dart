/// Admin → system analytics (P5-17, redesign v2): headline counts plus the
/// panel-wide no-show / utilisation figures.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme.dart';
import '../../../core/di.dart';
import '../../../core/observability/operational_metrics.dart';
import '../../../core/presentation/app_card.dart';
import '../../../core/presentation/app_scaffold.dart';
import '../../../core/presentation/responsive.dart';
import '../../../core/presentation/states.dart';
import '../../../l10n/app_localizations.dart';
import '../../staff_dashboard/application/staff_providers.dart';
import '../../tasks/presentation/task_detail_screen.dart' show workText;
import '../application/admin_providers.dart';

class SystemAnalyticsScreen extends ConsumerWidget {
  const SystemAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final stats = ref.watch(systemStatsProvider);
    final panel = ref.watch(clinicStatsProvider);
    return AppScaffold(
      title: t.systemAnalyticsTitle,
      body: RefreshIndicator(
        onRefresh: () async {
          ref
            ..invalidate(systemStatsProvider)
            ..invalidate(clinicStatsProvider);
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Space.maxContentWidth),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                Space.md,
                Space.sm,
                Space.md,
                Space.xxl,
              ),
              children: [
                SectionHeader(t.directoryHeader, overline: true),
                stats.when(
                  skipLoadingOnReload: true,
                  loading: () => const LoadingSkeleton(height: 160),
                  error: (e, _) =>
                      InlineBanner.error(t.couldNotLoadSystemStats),
                  data: (s) => AdaptiveColumns(
                    children: [
                      MetricTile(
                        value: '${s.patients}',
                        label: t.patientsAction,
                      ),
                      MetricTile(value: '${s.staff}', label: t.staffCountLabel),
                      MetricTile(value: '${s.admins}', label: t.adminsLabel),
                      MetricTile(
                        value: '${s.departments}',
                        label: t.departmentsLabel,
                      ),
                      MetricTile(
                        value: '${s.openFlags}',
                        label: t.openRiskFlagsLabel,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Space.md),
                SectionHeader(t.appointmentsLast90DaysHeader, overline: true),
                panel.when(
                  skipLoadingOnReload: true,
                  loading: () => const LoadingSkeleton(height: 120),
                  error: (e, _) =>
                      InlineBanner.error(t.couldNotLoadAppointmentStats),
                  data: (p) => AppCard(
                    child: Column(
                      children: [
                        _Row(
                          t.noShowRateLabel,
                          '${(p.noShowRate * 100).toStringAsFixed(1)}%',
                        ),
                        const Divider(height: Space.md),
                        _Row(
                          t.cancellationRateLabel,
                          '${(p.cancellationRate * 100).toStringAsFixed(1)}%',
                        ),
                        const Divider(height: Space.md),
                        _Row(t.completedLabel, '${p.completed}'),
                        const Divider(height: Space.md),
                        _Row(
                          workText(
                            context,
                            'Upcoming · next 90 days',
                            'القادمة · خلال 90 يوماً',
                          ),
                          '${p.upcoming}',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Space.sm),
                Text(
                  t.noShowRiskModelNote,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: Space.md),
                SectionHeader(t.operationalHealthHeader, overline: true),
                const _OperationalHealthCard(),
              ],
            ),
          ),
        ),
      ),
      centerBody: false,
    );
  }
}

/// Threshold breaches and crash-free rate from this session's privacy-safe
/// operational signals (Phase 9), with a JSON export for pilot evidence.
class _OperationalHealthCard extends ConsumerWidget {
  const _OperationalHealthCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final events = ref.read(operationalMetricsProvider).snapshot();
    final breaches = evaluateThresholds(events, now: DateTime.now());
    final crashFree = crashFreeSessionRate(events);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Row(
            t.crashFreeSessionsLabel,
            crashFree == null
                ? '—'
                : '${(crashFree * 100).toStringAsFixed(1)}%',
          ),
          const Divider(height: Space.md),
          _Row(t.operationalEventsLabel, '${events.length}'),
          const Divider(height: Space.md),
          if (breaches.isEmpty)
            InlineBanner.info(t.operationalHealthAllClear)
          else
            for (final b in breaches)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.sm),
                child: InlineBanner.error(
                  '${t.operationalBreachTitle(b.threshold.id, b.observed)}\n'
                  '${b.threshold.owner}: ${b.threshold.response}',
                ),
              ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              icon: const Icon(Icons.copy_outlined),
              label: Text(t.copyOperationalEvidence),
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: exportOperationalEvents(events)),
                );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(t.operationalEvidenceCopied)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // A long label wraps instead of pushing the number off screen.
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: Space.sm),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontFeatures: kTabularFigures,
          ),
        ),
      ],
    );
  }
}
