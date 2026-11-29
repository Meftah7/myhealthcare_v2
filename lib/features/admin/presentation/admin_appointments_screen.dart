import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/theme.dart';
import '../../../core/i18n/enum_labels.dart';
import '../../../core/presentation/app_card.dart';
import '../../../core/presentation/app_scaffold.dart';
import '../../../core/presentation/states.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/enums.dart';
import '../../../l10n/app_localizations.dart';
import '../../staff_dashboard/presentation/front_desk.dart';
import '../../workforce/role_navigation.dart';
import '../../workspace/workspace_repository.dart';
import '../../workspace/workspace_widgets.dart' show wallTime, wt;
import '../application/admin_providers.dart';
import 'admin_top_actions.dart';

class AdminAppointmentsScreen extends ConsumerStatefulWidget {
  const AdminAppointmentsScreen({super.key});

  @override
  ConsumerState<AdminAppointmentsScreen> createState() =>
      _AdminAppointmentsScreenState();
}

class _AdminAppointmentsScreenState
    extends ConsumerState<AdminAppointmentsScreen> {
  DateTime _day = clinicDay();
  String _query = '';
  String? _staffId;
  String? _departmentId;
  AppointmentStatus? _status;

  Future<void> _edit(Appointment visit) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => DeskRescheduleSheet(visit: visit),
    );
    if (mounted) {
      ref
        ..invalidate(adminAppointmentsOnDayProvider)
        ..invalidate(adminAppointmentByIdProvider)
        ..invalidate(adminUpcomingAppointmentsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String ar) => wt(context, en, ar);
    final strings = AppLocalizations.of(context)!;
    final material = MaterialLocalizations.of(context);
    final patients =
        ref.watch(adminPatientNamesProvider).valueOrNull ?? const {};
    final staff = ref.watch(adminStaffNamesProvider).valueOrNull ?? const {};
    final departments = {
      for (final entry
          in ref.watch(departmentsProvider).valueOrNull ?? const <Department>[])
        entry.id: entry.name,
    };
    final reference = GoRouterState.of(
      context,
    ).uri.queryParameters['appointment'];
    final provider = reference == null
        ? adminAppointmentsOnDayProvider(_day)
        : adminAppointmentByIdProvider(reference);
    final appointments = ref.watch(provider);

    return AppScaffold(
      title: t('Appointments', 'المواعيد'),
      actions: const [AdminTopActions()],
      onRefresh: () async => ref.invalidate(provider),
      children: [
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.xs,
          children: [
            FilledButton.icon(
              onPressed: () => unawaited(showDeskBookingFlow(context)),
              icon: const Icon(Icons.add),
              label: Text(t('Book for a patient', 'احجز لمريض')),
            ),
            if (reference == null) ...[
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month_outlined),
                label: Text(material.formatMediumDate(_day)),
                onPressed: () async {
                  final today = clinicDay();
                  final day = await showDatePicker(
                    context: context,
                    initialDate: _day,
                    firstDate: today.subtract(const Duration(days: 365)),
                    lastDate: today.add(const Duration(days: 365)),
                  );
                  if (day != null && mounted) {
                    setState(
                      () => _day = DateTime.utc(day.year, day.month, day.day),
                    );
                  }
                },
              ),
              TextButton(
                onPressed: () => setState(() => _day = clinicDay()),
                child: Text(t('Today', 'اليوم')),
              ),
            ] else
              OutlinedButton(
                onPressed: () => context.go(AppRoutes.adminAppointments),
                child: Text(t('View all appointments', 'عرض جميع المواعيد')),
              ),
          ],
        ),
        if (reference == null) ...[
          const SizedBox(height: Space.md),
          TextField(
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: t('Search by patient name', 'البحث باسم المريض'),
            ),
          ),
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              _Filter<String>(
                label: t('Clinician', 'الممارس'),
                allLabel: t('All staff', 'جميع الموظفين'),
                options: staff,
                value: _staffId,
                onChanged: (value) => setState(() => _staffId = value),
              ),
              _Filter<String>(
                label: t('Department', 'القسم'),
                allLabel: t('All departments', 'جميع الأقسام'),
                options: departments,
                value: _departmentId,
                onChanged: (value) => setState(() => _departmentId = value),
              ),
              _Filter<AppointmentStatus>(
                label: t('Status', 'الحالة'),
                allLabel: t('All statuses', 'جميع الحالات'),
                options: {
                  for (final status in AppointmentStatus.values)
                    status: status.label(context),
                },
                value: _status,
                onChanged: (value) => setState(() => _status = value),
              ),
            ],
          ),
        ],
        const SizedBox(height: Space.md),
        appointments.when(
          loading: () => const SkeletonList(),
          error: (_, _) => ErrorStateView(
            message: strings.couldNotLoadAppointmentsAdmin,
            onRetry: () => ref.invalidate(provider),
          ),
          data: (all) {
            final visits =
                all
                    .where(
                      (visit) => reference != null
                          ? visit.id == reference
                          : clinicDay(visit.slotStart) == _day &&
                                (_staffId == null ||
                                    visit.staffId == _staffId) &&
                                (_departmentId == null ||
                                    visit.departmentId == _departmentId) &&
                                (_status == null || visit.status == _status) &&
                                (patients[visit.patientId] ?? '')
                                    .toLowerCase()
                                    .contains(_query),
                    )
                    .toList()
                  ..sort((a, b) => a.slotStart.compareTo(b.slotStart));
            if (visits.isEmpty) {
              return EmptyState(
                icon: Icons.calendar_month_outlined,
                message: strings.noAppointmentsInView,
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final visit in visits)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Space.sm),
                    child: AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            patients[visit.patientId] ?? strings.rolePatient,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: Space.xxs),
                          Text(
                            [
                              material.formatMediumDate(
                                clinicDay(visit.slotStart),
                              ),
                              wallTime(
                                visit.slotStart.millisecondsSinceEpoch ~/ 1000,
                              ),
                              staff[visit.staffId] ?? strings.unassignedLabel,
                              ?departments[visit.departmentId],
                              visit.status.label(context),
                            ].join(' · '),
                          ),
                          if (visit.status == AppointmentStatus.booked ||
                              visit.status == AppointmentStatus.confirmed)
                            TextButton.icon(
                              onPressed: () => unawaited(_edit(visit)),
                              icon: const Icon(Icons.edit_outlined),
                              label: Text(
                                t('Edit appointment', 'تعديل الموعد'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Filter<T> extends StatelessWidget {
  const _Filter({
    required this.label,
    required this.allLabel,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String allLabel;
  final Map<T, String> options;
  final T? value;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 244,
    child: DropdownButtonFormField<T>(
      key: ValueKey((label, value)),
      initialValue: options.containsKey(value) ? value : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        DropdownMenuItem<T>(child: Text(allLabel)),
        for (final option in options.entries)
          DropdownMenuItem<T>(value: option.key, child: Text(option.value)),
      ],
      onChanged: onChanged,
    ),
  );
}
