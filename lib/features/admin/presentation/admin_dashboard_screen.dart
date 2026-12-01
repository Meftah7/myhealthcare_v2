import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/shared_mode.dart';
import '../../../app/theme/theme.dart';
import '../../../core/i18n/enum_labels.dart';
import '../../../core/ui/patient/patient_components.dart';
import '../../../domain/enums.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/application/session.dart';
import '../../staff_dashboard/presentation/staff_home.dart';
import '../../workspace/workspace_repository.dart';
import '../../workspace/workspace_widgets.dart';
import '../application/admin_providers.dart';
import 'admin_top_actions.dart';
import 'admin_quick_actions.dart';
import 'admin_workspace_screens.dart' show adminWorkProvider;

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
    // The work queue and the reports read the device database, so the shared
    // server does not offer them.
    final overdueWork = shared
        ? null
        : ref
              .watch(adminWorkProvider)
              .whenData(
                (items) => items
                    .where((item) => item.state == 'open' && item.overdue)
                    .length,
              );
    Widget attentionRow({
      required IconData icon,
      required String label,
      required PatientAccent accent,
      required VoidCallback onTap,
      Widget? subtitle,
      Widget? trailing,
    }) => ListTile(
      leading: Icon(icon, color: accent.colors(PatientPalette.of(context)).$1),
      title: Text(label),
      subtitle: subtitle,
      trailing: trailing,
      onTap: onTap,
    );
    const counting = SizedBox.square(
      dimension: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
    final uncounted = Tooltip(
      message: t('Count unavailable', 'العدد غير متاح'),
      child: const Icon(Icons.info_outline),
    );
    // Colour says whether something waits; the number says how much.
    PatientAccent waiting(AsyncValue<int>? count, PatientAccent busy) =>
        (count?.valueOrNull ?? 0) > 0 ? busy : PatientAccent.neutral;

    final attention = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(t('Needs attention', 'تحتاج إلى مراجعة')),
        SurfaceCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              if (overdueWork != null)
                attentionRow(
                  icon: Icons.work_outline,
                  label: t('Work', 'العمل'),
                  accent: waiting(overdueWork, PatientAccent.red),
                  // Under the title, so it keeps its width on a small phone.
                  subtitle: overdueWork.when(
                    data: (value) => Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: StatusBadge(
                        t('$value overdue', 'المتأخر: $value'),
                        accent: waiting(overdueWork, PatientAccent.red),
                      ),
                    ),
                    loading: () => const LinearProgressIndicator(),
                    error: (_, _) =>
                        Text(t('Count unavailable', 'العدد غير متاح')),
                  ),
                  // Pushed, so the work page has a back button to Home.
                  onTap: () => unawaited(context.push('/admin/work')),
                ),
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
                attentionRow(
                  icon: icon,
                  label: label,
                  accent: waiting(count, PatientAccent.amber),
                  trailing: count.when(
                    data: (value) => StatusBadge(
                      MaterialLocalizations.of(context).formatDecimal(value),
                      accent: waiting(count, PatientAccent.amber),
                    ),
                    loading: () => counting,
                    error: (_, _) => uncounted,
                  ),
                  onTap: () => context.go(route),
                ),
            ],
          ),
        ),
      ],
    );
    final upcoming = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(t('Upcoming appointments', 'المواعيد القادمة')),
        SurfaceCard(
          padding: const EdgeInsets.symmetric(vertical: Space.xs),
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
                      child: Text(
                        t('Retry appointments', 'إعادة تحميل المواعيد'),
                      ),
                    ),
                    data: (all) {
                      final now = DateTime.now();
                      final visits =
                          all
                              .where(
                                (visit) =>
                                    !visit.slotStart.isBefore(now) &&
                                    visit.status !=
                                        AppointmentStatus.cancelled &&
                                    visit.status !=
                                        AppointmentStatus.completed &&
                                    visit.status != AppointmentStatus.noShow,
                              )
                              .toList()
                            ..sort(
                              (a, b) => a.slotStart.compareTo(b.slotStart),
                            );
                      if (visits.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.all(Space.md),
                          child: Text(strings.noUpcomingAppointments),
                        );
                      }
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
                              leading: const Icon(Icons.event_outlined),
                              title: Text(
                                patients[visit.patientId] ??
                                    strings.rolePatient,
                              ),
                              subtitle: Text(
                                [
                                  wallDate(
                                    visit.slotStart.millisecondsSinceEpoch ~/
                                        1000,
                                  ),
                                  wallTime(
                                    visit.slotStart.millisecondsSinceEpoch ~/
                                        1000,
                                  ),
                                  staff[visit.staffId] ??
                                      strings.unassignedLabel,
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
        ),
      ],
    );
    final data = overview.valueOrNull;
    StaffFigure figure(
      String label,
      String key,
      IconData icon, {
      VoidCallback? onTap,
      String? caption,
    }) => StaffFigure(
      label: label,
      value: data == null ? '—' : '${workspaceStat(data, key) ?? '—'}',
      icon: icon,
      caption: caption,
      onTap: onTap,
    );
    void open(String route) => unawaited(context.push(route));

    return StaffHomeScaffold(
      // Room for the two lists side by side on a wide window.
      maxWidth: 1080,
      header: GreetingHeader(
        name: userName,
        greetingName: userName,
        line: MaterialLocalizations.of(context).formatFullDate(today),
        onAvatar: () => context.go(AppRoutes.adminProfile),
        actions: const AdminTopActions(),
      ),
      onRefresh: () async {
        ref
          ..invalidate(workspaceOverviewProvider)
          ..invalidate(adminWorkProvider)
          ..invalidate(adminUpcomingAppointmentsProvider)
          ..invalidate(pendingReferralRequestsProvider)
          ..invalidate(pendingSickLeaveRequestsProvider)
          ..invalidate(adminInvoiceTransactionsProvider)
          ..invalidate(sharedSickLeaveReviewsProvider)
          ..invalidate(sharedOnlinePaymentsProvider);
      },
      children: [
        SectionHeading(t('Clinic overview', 'نظرة عامة على العيادة')),
        StaffFigureGrid([
          figure(
            t('Total patients', 'إجمالي المرضى'),
            'patients',
            Icons.people_outline,
            caption: t('View users', 'عرض المستخدمين'),
            onTap: () => open(AppRoutes.adminUsers),
          ),
          figure(
            t('Total staff', 'إجمالي الموظفين'),
            'staff',
            Icons.badge_outlined,
            caption: t('View users', 'عرض المستخدمين'),
            onTap: () => open(AppRoutes.adminUsers),
          ),
          figure(
            t('Total rooms', 'إجمالي الغرف'),
            'rooms',
            Icons.meeting_room_outlined,
            caption: t('Manage rooms', 'إدارة الغرف'),
            onTap: () => open('/admin/rooms'),
          ),
          figure(
            t('Consultations', 'الاستشارات'),
            'consultations',
            Icons.medical_services_outlined,
            caption: data == null
                ? null
                : t('Last ${data['days']} days', 'آخر ${data['days']} أيام'),
            onTap: shared ? null : () => open('/admin/reports'),
          ),
        ]),
        if (overview.hasError)
          TextButton(
            onPressed: () => ref.invalidate(workspaceOverviewProvider),
            child: Text(t('Retry figures', 'إعادة تحميل الأرقام')),
          ),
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
                  children: [attention, upcoming],
                ),
        ),
        if (!shared) ...[
          const SizedBox(height: Space.md),
          SoftActionButton(
            label: t('View reports', 'عرض التقارير'),
            icon: Icons.insights_outlined,
            onPressed: () => open('/admin/reports'),
          ),
          SectionHeading(t('Quick actions', 'إجراءات سريعة')),
          const AdminQuickActions(),
        ],
      ],
    );
  }
}
