/// Admin queue for doctor→admin referral requests. The doctor supplied a
/// clinical reason mid-consultation; here the admin decides department-vs-
/// hospital and the exact target, then executes it (a department referral
/// opens a walk-in ticket; a hospital referral produces a downloadable letter).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme.dart';
import '../../../core/presentation/app_card.dart';
import '../../../core/presentation/app_scaffold.dart';
import '../../../core/presentation/feedback.dart';
import '../../../core/di.dart';
import '../../../core/i18n/enum_labels.dart';
import '../../../app/router.dart';
import '../../../app/shared_mode.dart';
import '../../../core/presentation/responsive.dart';
import '../../../core/presentation/states.dart';
import '../../../core/result.dart';
import '../../../core/utils/format.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/enums.dart';
import '../../../l10n/app_localizations.dart';
import '../application/admin_providers.dart';
import '../../auth/application/session.dart';
import 'admin_request_tabs.dart';
import 'admin_top_actions.dart';
import 'admin_workspace_shared.dart';
import '../../booking/application/booking_providers.dart'
    show departmentStaffProvider;
import '../../staff_dashboard/presentation/role_workspaces.dart'
    show DeskBookingSheet;

class AdminReferralRequestsScreen extends ConsumerStatefulWidget {
  const AdminReferralRequestsScreen({super.key});

  @override
  ConsumerState<AdminReferralRequestsScreen> createState() =>
      _AdminReferralRequestsState();
}

class _AdminReferralRequestsState
    extends ConsumerState<AdminReferralRequestsScreen> {
  bool get _history =>
      GoRouterState.of(context).uri.queryParameters['view'] == 'history';
  String _query = '';

  @override
  Widget build(BuildContext context) {
    String t(String en, String ar) => adminText(context, en, ar);
    final strings = AppLocalizations.of(context)!;
    final provider = _history
        ? reviewedReferralRequestsProvider
        : pendingReferralRequestsProvider;
    final patients = {
      for (final patient
          in ref.watch(usersByRoleProvider(UserRole.patient)).valueOrNull ??
              const <User>[])
        patient.id: patient,
    };
    final clinicians =
        ref.watch(referralRequesterNamesProvider).valueOrNull ?? const {};
    final departments = {
      for (final department
          in ref.watch(departmentsProvider).valueOrNull ?? const <Department>[])
        department.id: department.name,
    };
    final visits = {
      for (final visit
          in ref.watch(allAppointmentsProvider).valueOrNull ??
              const <Appointment>[])
        visit.id: visit,
    };
    final shared = ref.watch(sharedModeProvider);
    return AppScaffold(
      title: strings.referralRequestsTitle,
      actions: const [AdminTopActions()],
      onRefresh: () async => ref.invalidate(provider),
      children: [
        AdminRequestTabs(
          sickLeave: false,
          history: _history,
          onHistoryChanged: (value) => context.go(
            value
                ? '${AppRoutes.adminRequests}?view=history'
                : AppRoutes.adminRequests,
          ),
          onQueryChanged: (value) =>
              setState(() => _query = value.trim().toLowerCase()),
        ),
        ref
            .watch(provider)
            .when(
              loading: () => const SkeletonList(),
              error: (_, _) => ErrorStateView(
                message: strings.couldNotLoadQueue,
                onRetry: () => ref.invalidate(provider),
              ),
              data: (queue) {
                final list = queue
                    .where(
                      (r) =>
                          _query.isEmpty ||
                          (patients[r.patientId]?.fullName
                                  .toLowerCase()
                                  .contains(_query) ??
                              false) ||
                          (patients[r.patientId]?.nationalId?.contains(
                                _query,
                              ) ??
                              false),
                    )
                    .toList();
                if (list.isEmpty) {
                  return EmptyState(
                    icon: Icons.forward_to_inbox_outlined,
                    message: _query.isNotEmpty
                        ? t(
                            'No referrals match your search.',
                            'لا توجد إحالات مطابقة للبحث.',
                          )
                        : _history
                        ? t(
                            'No reviewed referrals yet.',
                            'لا توجد إحالات تمت مراجعتها.',
                          )
                        : strings.noReferralRequestsWaiting,
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final request in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: Space.sm),
                        child: _RequestCard(
                          key: ValueKey(request.id),
                          request: request,
                          patientName:
                              patients[request.patientId]?.fullName ??
                              strings.rolePatient,
                          doctorName:
                              clinicians[request.requestedByStaffId] ??
                              strings.aClinicianFallback,
                          sourceDepartment:
                              departments[visits[request.appointmentId]
                                  ?.departmentId],
                          destination:
                              departments[request.receivingDepartmentId],
                          specialist: clinicians[request.ownerStaffId],
                          shared: shared,
                          history: _history,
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

class _RequestCard extends ConsumerWidget {
  const _RequestCard({
    required this.request,
    required this.patientName,
    required this.doctorName,
    required this.sourceDepartment,
    required this.destination,
    required this.specialist,
    required this.shared,
    required this.history,
    super.key,
  });

  final ReferralRequest request;
  final String patientName;
  final String doctorName;
  final String? sourceDepartment;
  final String? destination;
  final String? specialist;
  final bool shared;
  final bool history;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(patientName, style: theme.textTheme.titleMedium),
          const SizedBox(height: Space.xxs),
          Text(
            t.requestedByOn(doctorName, fmtDate(request.createdAt)),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: Space.sm),
          Text(request.reason, style: theme.textTheme.bodyMedium),
          Text(request.status.label(context)),
          if (sourceDepartment case final name?)
            Text(
              '${adminText(context, 'Referring department', 'القسم المحيل')} · $name',
            ),
          if (destination case final name?)
            Text(
              '${adminText(context, 'Receiving department', 'القسم المستلم')} · $name',
            ),
          if (destination != null && specialist != null)
            Text(
              '${adminText(context, 'Specialist', 'الأخصائي')} · $specialist',
            ),
          if (request.decidedAt case final date?) Text(fmtDateTime(date)),
          if (request.handoverNote case final reason?) Text(reason),
          if (request.decisionNote case final reason?) Text(reason),
          const SizedBox(height: Space.sm),
          if (!history ||
              request.status == ReferralRequestStatus.clarificationRequested)
            AdaptiveFormRow(
              children: [
                FilledButton(
                  onPressed: () => unawaited(_accept(context, ref)),
                  child: Text(
                    adminText(context, 'Accept referral', 'قبول الإحالة'),
                  ),
                ),
                if (request.status == ReferralRequestStatus.pending)
                  OutlinedButton(
                    onPressed: () => unawaited(_reject(context, ref)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.error,
                      side: BorderSide(
                        color: scheme.error.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      adminText(
                        context,
                        'Return for correction',
                        'إعادة للتصحيح',
                      ),
                    ),
                  ),
              ],
            ),
          if (!shared &&
              !history &&
              request.status == ReferralRequestStatus.pending)
            TextButton(
              onPressed: () => unawaited(_action(context, ref)),
              child: Text(
                adminText(
                  context,
                  'Prepare referral letter',
                  'إعداد خطاب الإحالة',
                ),
              ),
            ),
          if (request.linkedAppointmentId case final appointmentId?)
            TextButton(
              onPressed: () => context.go(
                '${AppRoutes.adminAppointments}?appointment=${Uri.encodeQueryComponent(appointmentId)}',
              ),
              child: Text(adminText(context, 'View appointment', 'عرض الموعد')),
            )
          else if (request.status == ReferralRequestStatus.accepted &&
              request.receivingDepartmentId != null)
            FilledButton(
              onPressed: () => unawaited(_book(context, ref)),
              child: Text(
                adminText(
                  context,
                  'Book referral appointment',
                  'حجز موعد الإحالة',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _accept(BuildContext context, WidgetRef ref) async {
    final accepted = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AcceptReferralSheet(request: request),
    );
    if (accepted == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            adminText(
              context,
              'Referral accepted. Open History to book the appointment.',
              'تم قبول الإحالة. افتح السجل لحجز الموعد.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _book(BuildContext context, WidgetRef ref) async {
    final department = request.receivingDepartmentId!;
    final result = await ref
        .read(patientRepositoryProvider)
        .byId(request.patientId);
    if (!context.mounted) return;
    if (result case Err(:final failure)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failure.message)));
      return;
    }
    final staff = await ref
        .read(departmentStaffProvider(department).future)
        .catchError((Object _) => <Staff>[]);
    if (!context.mounted) return;
    final clinician = staff
        .where(
          (s) =>
              s.id == request.ownerStaffId &&
              s.takesAppointments &&
              s.user.isActive,
        )
        .firstOrNull;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DeskBookingSheet(
        patient: result.valueOrNull!,
        referral: request,
        initialClinician: clinician,
      ),
    );
  }

  Future<void> _action(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final result = await showModalBottomSheet<Result<MedicalRecord>>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: _ActionSheet(request: request, patientName: patientName),
      ),
    );
    if (result == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (result) {
          Ok() => t.patientReferredSnackbar(patientName),
          Err(:final failure) => describeFailure(
            AppLocalizations.of(context)!,
            failure,
          ).message,
        }),
      ),
    );
  }

  Future<void> _reject(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context)!;
    String? detail;
    var reason = '';
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          adminText(context, 'Return for correction', 'إعادة للتصحيح'),
        ),
        content: TextField(
          onChanged: (value) => reason = value,
          autofocus: true,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(
            hintText: adminText(
              context,
              'What needs to change?',
              'ما الذي يحتاج إلى تعديل؟',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(reason.trim()),
            child: Text(adminText(context, 'Return request', 'إعادة الطلب')),
          ),
        ],
      ),
    );
    if (note == null || note.isEmpty || !context.mounted) return;
    final actor = ref.read(currentUserProvider);
    if (actor == null) return;
    final result = await ref
        .read(referralRequestRepositoryProvider)
        .transition(
          id: request.id,
          status: ReferralRequestStatus.clarificationRequested,
          actorId: actor.id,
          ownerStaffId: request.ownerStaffId ?? request.requestedByStaffId,
          handoverNote: note,
          expectedVersion: request.version,
        );
    if (result case Err(:final failure)) detail = failure.message;
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          detail ??
              adminText(
                context,
                'Request returned for correction.',
                'تمت إعادة الطلب للتصحيح.',
              ),
        ),
      ),
    );
    if (result.isOk) {
      ref
        ..invalidate(pendingReferralRequestsProvider)
        ..invalidate(reviewedReferralRequestsProvider);
    }
  }
}

class _AcceptReferralSheet extends ConsumerStatefulWidget {
  const _AcceptReferralSheet({required this.request});
  final ReferralRequest request;

  @override
  ConsumerState<_AcceptReferralSheet> createState() => _AcceptReferralState();
}

class _AcceptReferralState extends ConsumerState<_AcceptReferralSheet> {
  String? _department;
  String? _specialist;
  String? _error;
  bool _busy = false;

  Future<void> _save() async {
    final department = _department;
    if (department == null || _busy) return;
    setState(() => _busy = true);
    final result = await ref
        .read(referralRequestRepositoryProvider)
        .acceptForBooking(
          id: widget.request.id,
          departmentId: department,
          specialistId: _specialist,
          expectedVersion: widget.request.version,
        );
    if (!mounted) return;
    switch (result) {
      case Ok():
        ref
          ..invalidate(pendingReferralRequestsProvider)
          ..invalidate(reviewedReferralRequestsProvider);
        Navigator.pop(context, true);
      case Err(:final failure):
        setState(() {
          _busy = false;
          _error = failure.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String ar) => adminText(context, en, ar);
    final departments = ref.watch(departmentsProvider);
    final department = _department;
    final clinicians = department == null
        ? null
        : ref.watch(departmentStaffProvider(department));
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Space.md,
        Space.sm,
        Space.md,
        Space.md + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('Accept referral', 'قبول الإحالة'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: Space.md),
          departments.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => TextButton(
              onPressed: () => ref.invalidate(departmentsProvider),
              child: Text(t('Retry departments', 'إعادة تحميل الأقسام')),
            ),
            data: (values) => DropdownButtonFormField<String>(
              initialValue: department,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: t('Receiving department', 'القسم المستلم'),
              ),
              items: [
                for (final value in values)
                  DropdownMenuItem(value: value.id, child: Text(value.name)),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() {
                      _department = value;
                      _specialist = null;
                    }),
            ),
          ),
          if (clinicians != null) ...[
            const SizedBox(height: Space.sm),
            clinicians.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => TextButton(
                onPressed: () =>
                    ref.invalidate(departmentStaffProvider(department!)),
                child: Text(t('Retry specialists', 'إعادة تحميل الأخصائيين')),
              ),
              data: (values) => DropdownButtonFormField<String>(
                key: ValueKey(department),
                initialValue: _specialist,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: t('Specialist (optional)', 'الأخصائي (اختياري)'),
                ),
                items: [
                  DropdownMenuItem<String>(
                    child: Text(t('Any specialist', 'أي أخصائي')),
                  ),
                  for (final value in values.where(
                    (s) => s.takesAppointments && s.user.isActive,
                  ))
                    DropdownMenuItem(
                      value: value.id,
                      child: Text(clinicianName(value.fullName)),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _specialist = value),
              ),
            ),
          ],
          if (_error case final message?) Text(message),
          const SizedBox(height: Space.md),
          FilledButton(
            onPressed: department == null || _busy
                ? null
                : () => unawaited(_save()),
            child: Text(
              _busy
                  ? t('Saving…', 'جارٍ الحفظ…')
                  : t('Accept referral', 'قبول الإحالة'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionSheet extends ConsumerStatefulWidget {
  const _ActionSheet({required this.request, required this.patientName});

  final ReferralRequest request;
  final String patientName;

  @override
  ConsumerState<_ActionSheet> createState() => _ActionSheetState();
}

class _ActionSheetState extends ConsumerState<_ActionSheet> {
  bool _external = false;
  String? _departmentId;
  String _hospital = kReferralHospitals.first;
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _valid => _external || _departmentId != null;

  Future<void> _submit(List<Department> departments) async {
    setState(() => _busy = true);
    final dept = _external
        ? null
        : departments.firstWhere((d) => d.id == _departmentId);
    final result = await ref
        .read(adminActionsProvider)
        .actionReferralRequest(
          request: widget.request,
          destination: _external ? _hospital : dept!.name,
          external: _external,
          departmentId: _external ? null : _departmentId,
          decisionNote: _note.text.trim().isEmpty ? null : _note.text.trim(),
        );
    if (!mounted) return;
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final departments = ref.watch(departmentsProvider);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.actionReferralTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: Space.xxs),
            Text(
              widget.patientName,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: Space.sm),
            Container(
              padding: const EdgeInsets.all(Space.sm),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: Radii.cardSmall,
              ),
              child: Text(
                widget.request.reason,
                style: theme.textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: Space.md),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(t.anotherDepartmentSegment),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(t.anotherHospitalSegment),
                ),
              ],
              selected: {_external},
              onSelectionChanged: (s) => setState(() => _external = s.first),
            ),
            const SizedBox(height: Space.md),
            if (_external)
              DropdownButtonFormField<String>(
                initialValue: _hospital,
                decoration: InputDecoration(labelText: t.hospitalLabel),
                items: [
                  for (final h in kReferralHospitals)
                    DropdownMenuItem(value: h, child: Text(h)),
                ],
                onChanged: (v) => setState(() => _hospital = v ?? _hospital),
              )
            else
              departments.maybeWhen(
                data: (list) => DropdownButtonFormField<String>(
                  initialValue: _departmentId,
                  decoration: InputDecoration(labelText: t.departmentLabel),
                  items: [
                    for (final d in list)
                      DropdownMenuItem(
                        value: d.id,
                        child: Text(
                          d.name,
                          style: TextStyle(color: theme.colorScheme.onSurface),
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _departmentId = v),
                ),
                orElse: () => const LoadingSkeleton(height: 56),
              ),
            const SizedBox(height: Space.sm),
            TextField(
              controller: _note,
              decoration: InputDecoration(
                labelText: t.noteForRecordOptionalLabel,
              ),
            ),
            const SizedBox(height: Space.lg),
            FilledButton(
              onPressed: (_busy || !_valid)
                  ? null
                  : () => _submit(departments.valueOrNull ?? const []),
              child: _busy
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(t.referPatientAction),
            ),
          ],
        ),
      ),
    );
  }
}
