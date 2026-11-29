import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/shared_mode.dart';
import '../../../app/theme/theme.dart';
import '../../../core/i18n/enum_labels.dart';
import '../../../core/presentation/app_scaffold.dart';
import '../../../core/ui/patient/patient_components.dart';
import '../../../domain/enums.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/application/session.dart';
import '../../staff_dashboard/presentation/front_desk.dart';
import '../../workspace/workspace_repository.dart';
import '../../workspace/workspace_widgets.dart';
import '../application/admin_providers.dart';
import 'admin_top_actions.dart';
import 'admin_quick_actions.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String t(String en, String ar) => wt(context, en, ar);
    final strings = AppLocalizations.of(context)!;
    final today = clinicDay();
    final overview = ref.watch(workspaceOverviewProvider);
    final userName =
        ref.watch(currentUserProvider)?.fullName ?? strings.roleAdmin;
    // Shared server: the counts come from the same server queues the
    // Requests and Payments lists show.
    final shared = ref.watch(sharedModeProvider);
    final sickLeaveCount = shared
        ? ref
              .watch(sharedSickLeaveReviewsProvider(false))
              .whenData((items) => items.length)
        : ref
              .watch(pendingSickLeaveRequestsProvider)
              .whenData((items) => items.length);
    final paymentCount = shared
        ? ref
              .watch(sharedOnlinePaymentsProvider(pendingOnlinePayments))
              .whenData((queue) => queue.rows.length)
        : ref
              .watch(adminInvoiceTransactionsProvider)
              .whenData(
                (items) => items.where((item) => item.isInFlight).length,
              );
    final attention = WorkspaceSection(
      t('Needs attention', 'تحتاج إلى مراجعة'),
      child: Column(
        children: [
          for (final (label, icon, count, route) in [
            (
              t('Referrals to review', 'الإحالات للمراجعة'),
              Icons.assignment_outlined,
              ref
                  .watch(pendingReferralRequestsProvider)
                  .whenData((items) => items.length),
              AppRoutes.adminRequests,
            ),
            (
              t('Sick leaves to review', 'الإجازات المرضية للمراجعة'),
              Icons.medical_information_outlined,
              sickLeaveCount,
              AppRoutes.adminSickLeaveRequests,
            ),
            (
              t('Payments to check', 'المدفوعات للتحقق'),
              Icons.receipt_long_outlined,
              paymentCount,
              '${AppRoutes.adminBilling}?view=to-check',
            ),
          ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(icon),
              title: Text(label),
              trailing: count.when(
                data: (value) => Text(
                  MaterialLocalizations.of(context).formatDecimal(value),
                ),
                loading: () => const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                error: (_, _) => Tooltip(
                  message: t('Count unavailable', 'العدد غير متاح'),
                  child: const Icon(Icons.info_outline),
                ),
              ),
              onTap: () => context.go(route),
            ),
        ],
      ),
    );
    final upcoming = WorkspaceSection(
      t('Upcoming appointments', 'المواعيد القادمة'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ref
              .watch(adminUpcomingAppointmentsProvider)
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => TextButton(
                  onPressed: () =>
                      ref.invalidate(adminUpcomingAppointmentsProvider),
                  child: Text(t('Retry appointments', 'إعادة تحميل المواعيد')),
                ),
                data: (all) {
                  final now = DateTime.now();
                  final visits =
                      all
                          .where(
                            (visit) =>
                                !visit.slotStart.isBefore(now) &&
                                visit.status != AppointmentStatus.cancelled &&
                                visit.status != AppointmentStatus.completed &&
                                visit.status != AppointmentStatus.noShow,
                          )
                          .toList()
                        ..sort((a, b) => a.slotStart.compareTo(b.slotStart));
                  if (visits.isEmpty)
                    return Text(strings.noUpcomingAppointments);
                  final patients =
                      ref.watch(adminPatientNamesProvider).valueOrNull ??
                      const {};
                  final staff =
                      ref.watch(adminStaffNamesProvider).valueOrNull ??
                      const {};
                  final departments = {
                    for (final department
                        in ref.watch(departmentsProvider).valueOrNull ??
                            const [])
                      department.id: department.name,
                  };
                  return Column(
                    children: [
                      for (final visit in visits.take(4))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            patients[visit.patientId] ?? strings.rolePatient,
                          ),
                          subtitle: Text(
                            [
                              wallDate(
                                visit.slotStart.millisecondsSinceEpoch ~/ 1000,
                              ),
                              wallTime(
                                visit.slotStart.millisecondsSinceEpoch ~/ 1000,
                              ),
                              staff[visit.staffId] ?? strings.unassignedLabel,
                              ?departments[visit.departmentId],
                              visit.status.label(context),
                            ].join(' · '),
                          ),
                          onTap: () => context.go(
                            '${AppRoutes.adminAppointments}?appointment=${Uri.encodeQueryComponent(visit.id)}',
                          ),
                        ),
                    ],
                  );
                },
              ),
          TextButton(
            onPressed: () => context.go(AppRoutes.adminAppointments),
            child: Text(t('View all appointments', 'عرض جميع المواعيد')),
          ),
        ],
      ),
    );

    return AppScaffold(
      title: userName,
      actions: const [AdminTopActions()],
      onRefresh: () async {
        ref
          ..invalidate(workspaceOverviewProvider)
          ..invalidate(adminUpcomingAppointmentsProvider)
          ..invalidate(pendingReferralRequestsProvider)
          ..invalidate(pendingSickLeaveRequestsProvider)
          ..invalidate(adminInvoiceTransactionsProvider)
          ..invalidate(sharedSickLeaveReviewsProvider)
          ..invalidate(sharedOnlinePaymentsProvider);
      },
      children: [
        Text(MaterialLocalizations.of(context).formatFullDate(today)),
        const SizedBox(height: Space.sm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.icon(
            onPressed: () => unawaited(showDeskBookingFlow(context)),
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(t('Book for a patient', 'احجز لمريض')),
          ),
        ),
        const SizedBox(height: Space.lg),
        LayoutBuilder(
          builder: (_, box) => box.maxWidth >= 720
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: attention),
                    const SizedBox(width: Space.md),
                    Expanded(child: upcoming),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    attention,
                    const SizedBox(height: Space.md),
                    upcoming,
                  ],
                ),
        ),
        const SizedBox(height: Space.lg),
        WorkspaceSection(
          t('Clinic overview', 'نظرة عامة على العيادة'),
          child: WorkspaceAsync(
            value: overview,
            retry: () => ref.invalidate(workspaceOverviewProvider),
            builder: (data) => Wrap(
              spacing: Space.sm,
              runSpacing: Space.sm,
              children: [
                for (final (label, key) in [
                  (t('Total patients', 'إجمالي المرضى'), 'patients'),
                  (t('Consultations', 'الاستشارات'), 'consultations'),
                  (t('Total staff', 'إجمالي الموظفين'), 'staff'),
                  (t('Total rooms', 'إجمالي الغرف'), 'rooms'),
                ])
                  SizedBox(
                    width: 160,
                    child: SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label),
                          Text(
                            '${workspaceStat(data, key) ?? '—'}',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          if (key == 'consultations')
                            Text(
                              t(
                                'Last ${data['days']} days',
                                'آخر ${data['days']} أيام',
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (!ref.watch(sharedModeProvider))
          WorkspaceSection(
            t('Quick actions', 'إجراءات سريعة'),
            child: const AdminQuickActions(),
          ),
      ],
    );
  }
}
