/// My statistics (P5-13, redesign v2): the signed-in staff member's own work
/// over the last 7, 30 or 90 days. Doctors and dentists see patients, visits,
/// sick leaves, prescriptions and attendance; nurses see intakes, vitals and
/// tasks; pharmacists see dispensing and stock.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shared_mode.dart';
import '../../../app/theme/theme.dart';
import '../../../core/presentation/app_card.dart';
import '../../../core/presentation/app_scaffold.dart';
import '../../../core/presentation/readable_label.dart';
import '../../../core/presentation/responsive.dart';
import '../../../core/presentation/states.dart';
import '../../../domain/enums.dart';
import '../../../l10n/app_localizations.dart';
import '../../tasks/presentation/task_detail_screen.dart' show workText;
import '../../workforce/role_navigation.dart' show currentStaffRoleProvider;
import '../application/staff_providers.dart';

class PanelAnalyticsScreen extends ConsumerWidget {
  const PanelAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final days = ref.watch(panelWindowProvider);
    final profile = ref.watch(staffProfileProvider);
    final role = ref.watch(currentStaffRoleProvider);
    final shared = ref.watch(sharedModeProvider);
    String w(String en, String ar) => workText(context, en, ar);

    return AppScaffold(
      title: t.panelAnalyticsTitle,
      body: Center(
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
              Wrap(
                spacing: Space.xs,
                runSpacing: Space.xs,
                children: [
                  for (final n in panelWindowOptions)
                    ChoiceChip(
                      key: ValueKey('stats-window-$n'),
                      selected: n == days,
                      onSelected: (_) =>
                          ref.read(panelWindowProvider.notifier).state = n,
                      label: Text(
                        w('$n days', n == 7 ? '$n أيام' : '$n يوماً'),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: Space.sm),
              if (profile.isLoading)
                const LinearProgressIndicator()
              else if (!hasOwnStatistics(role, shared: shared))
                ReadableLabel(
                  w(
                    'There are no statistics for your role.',
                    'لا توجد إحصائيات لدورك.',
                  ),
                )
              else if (role!.takesAppointments)
                ..._clinician(context, ref)
              else
                ..._support(context, ref, role),
            ],
          ),
        ),
      ),
      centerBody: false,
    );
  }

  /// A doctor's or dentist's figures.
  List<Widget> _clinician(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final stats = ref.watch(panelStatsProvider);
    String w(String en, String ar) => workText(context, en, ar);
    // A figure that could not be read is shown as unknown, never as zero.
    String count(int? n) => n == null ? '—' : '$n';
    return stats.when(
      skipLoadingOnReload: true,
      loading: () => const [LinearProgressIndicator()],
      error: (e, _) => [
        ErrorStateView(
          message: t.couldNotComputeAnalytics,
          onRetry: () => ref.invalidate(panelStatsProvider),
        ),
      ],
      data: (s) => [
        SectionHeader(t.lastNDays(s.windowDays), overline: true),
        AdaptiveColumns(
          children: [
            MetricTile(
              value: '${s.patientsSeen}',
              label: w('Patients seen', 'المرضى الذين تمت معاينتهم'),
              caption: w('different patients', 'مرضى مختلفون'),
            ),
            MetricTile(
              value: '${s.completed}',
              label: t.completedLabel,
              caption: t.perDayCaption(s.keptPerDay.toStringAsFixed(1)),
            ),
            MetricTile(
              value: '${s.upcoming}',
              label: t.upcomingLabel,
              caption: w(
                'booked, next 90 days',
                'محجوزة خلال 90 يوماً القادمة',
              ),
            ),
            MetricTile(
              value: count(s.sickLeaves),
              label: w('Sick leaves', 'الإجازات المرضية'),
              caption: w('approved', 'المعتمدة'),
            ),
            MetricTile(
              value: count(s.prescriptions),
              label: w('Prescriptions', 'الوصفات الطبية'),
              caption: w('medicines prescribed', 'أدوية موصوفة'),
            ),
            MetricTile(
              value: count(s.resultsWaiting),
              label: w('Results waiting', 'نتائج بانتظار المراجعة'),
              caption: w('to review now', 'للمراجعة الآن'),
            ),
            MetricTile(
              value: s.averageWaitMinutes == null
                  ? '—'
                  : w(
                      '${s.averageWaitMinutes} min',
                      '${s.averageWaitMinutes} دقيقة',
                    ),
              label: w('Average waiting time', 'متوسط وقت الانتظار'),
              caption: w(
                'from appointment time to call',
                'من موعد الزيارة حتى النداء',
              ),
            ),
            MetricTile(
              value: '${(s.noShowRate * 100).toStringAsFixed(1)}%',
              label: t.noShowRateLabel,
              caption: t.noShowRateCaption(s.noShow, s.completed + s.noShow),
            ),
            MetricTile(
              value: '${(s.cancellationRate * 100).toStringAsFixed(1)}%',
              label: t.cancellationRateLabel,
              caption: t.cancelledCaption(s.cancelled),
            ),
          ],
        ),
      ],
    );
  }

  /// A nurse's or pharmacist's figures.
  List<Widget> _support(BuildContext context, WidgetRef ref, StaffRole role) {
    final t = AppLocalizations.of(context)!;
    final days = ref.watch(panelWindowProvider);
    final stats = ref.watch(roleStatsProvider);
    String w(String en, String ar) => workText(context, en, ar);
    final now = w('now', 'الآن');
    final mine = w('by you', 'بواسطتك');
    // (figure, English, Arabic, caption)
    final figures = role == StaffRole.pharmacist
        ? [
            ('dispensed', 'Medicines dispensed', 'الأدوية المصروفة', mine),
            ('patientsServed', 'Patients served', 'المرضى المخدومون', mine),
            ('partialOrHeld', 'Partial or on hold', 'صرف جزئي أو معلّق', mine),
            ('questions', 'Questions to doctors', 'استفسارات للأطباء', mine),
            ('waiting', 'Waiting to dispense', 'بانتظار الصرف', now),
            (
              'stockAlerts',
              'Stock warnings',
              'تنبيهات المخزون',
              w('low or expiring', 'منخفض أو قارب على الانتهاء'),
            ),
          ]
        : [
            (
              'intakesCompleted',
              'Intakes completed',
              'التقييمات المكتملة',
              mine,
            ),
            (
              'patientsCaredFor',
              'Patients cared for',
              'المرضى الذين تمت رعايتهم',
              mine,
            ),
            (
              'vitalsRecorded',
              'Vitals recorded',
              'العلامات الحيوية المسجلة',
              mine,
            ),
            ('intakesWaiting', 'Intakes waiting', 'تقييمات بانتظارك', now),
            ('tasksCompleted', 'Tasks completed', 'المهام المنجزة', mine),
            ('openTasks', 'Open tasks', 'المهام المفتوحة', now),
          ];
    return stats.when(
      skipLoadingOnReload: true,
      loading: () => const [LinearProgressIndicator()],
      error: (e, _) => [
        ErrorStateView(
          message: t.couldNotComputeAnalytics,
          onRetry: () => ref.invalidate(roleStatsProvider),
        ),
      ],
      data: (s) => [
        SectionHeader(t.lastNDays(days), overline: true),
        AdaptiveColumns(
          children: [
            for (final (key, en, ar, caption) in figures)
              MetricTile(
                value: '${s[key] ?? '—'}',
                label: w(en, ar),
                caption: caption,
              ),
          ],
        ),
      ],
    );
  }
}
