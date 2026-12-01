/// Front desk: change any detail of a visit that has not started — the
/// department, clinician, day and time, visit type and reason.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme.dart';
import '../../../core/di.dart';
import '../../../core/failures.dart';
import '../../../core/presentation/readable_label.dart';
import '../../../core/result.dart';
import '../../../core/ui/patient/patient_components.dart';
import '../../../core/utils/format.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/enums.dart';
import '../../../domain/repositories/appointment_repository.dart';
import '../../booking/application/booking_providers.dart';
import '../../tasks/presentation/task_detail_screen.dart' show workText;
import '../../workforce/role_navigation.dart' show deskDayAppointmentsProvider;
import '../../workforce/workforce_repository.dart';
import '../../workspace/workspace_repository.dart';
import 'front_desk.dart' show deskArrivalsProvider, deskTime;
import 'role_workspaces.dart' show staffFailureText;

class DeskEditAppointmentSheet extends ConsumerStatefulWidget {
  const DeskEditAppointmentSheet({required this.visit, super.key});
  final Appointment visit;

  @override
  ConsumerState<DeskEditAppointmentSheet> createState() => _EditState();
}

class _EditState extends ConsumerState<DeskEditAppointmentSheet> {
  /// Null until the desk picks another clinic.
  String? _pickedDepartment;
  late String? _staffId = widget.visit.staffId;
  late DateTime _day = widget.visit.slotStart.isAfter(DateTime.now())
      ? widget.visit.slotStart
      : DateTime.now();
  late VisitType _visitType = widget.visit.visitType;
  late final _reason = TextEditingController(
    text: widget.visit.reasonText ?? '',
  );

  /// Null keeps the current time.
  OpenSlot? _slot;
  Future<Result<List<OpenSlot>>>? _slots;
  bool _checked = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSlots();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _loadSlots() {
    _slot = null;
    final staff = _staffId;
    _slots = staff == null
        ? null
        : ref.read(appointmentRepositoryProvider).openSlots(staff, _day);
  }

  bool get _sameClinician => _staffId == widget.visit.staffId;

  /// A new clinician needs one of their own open times.
  bool get _ready =>
      _checked &&
      !_busy &&
      _staffId != null &&
      (_slot != null || _sameClinician);

  Future<void> _save() async {
    if (!_ready) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final visit = widget.visit;
    final result = await ref
        .read(appointmentRepositoryProvider)
        .deskEdit(
          id: visit.id,
          staffId: _staffId!,
          start: _slot?.start ?? visit.slotStart,
          end: _slot?.end ?? visit.slotEnd,
          visitType: _visitType,
          reasonText: _reason.text,
          expectedVersion: visit.version,
        );
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        ref
          ..invalidate(deskDayAppointmentsProvider)
          ..invalidate(deskArrivalsProvider)
          ..invalidate(workforceDataProvider('home'));
        // Show the booking on its (possibly new) day.
        ref.read(workspaceDayProvider.notifier).state = clinicDay(
          value.slotStart,
        );
        Navigator.pop(context);
      case Err(:final failure):
        setState(() {
          _busy = false;
          _error = failure.message;
          if (failure is ConflictFailure) _loadSlots();
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String ar) => workText(context, en, ar);
    final theme = Theme.of(context);
    final departments = ref.watch(departmentsProvider);
    final visit = widget.visit;
    final nurses = ref.watch(deskNursesProvider).valueOrNull ?? const [];
    // A nurse visit sits under "Nursing", not under the nurse's department.
    final home = nurses.any((n) => n.id == visit.staffId)
        ? nursingChoice
        : visit.departmentId;
    final departmentId = _pickedDepartment ?? home;
    final nursing = departmentId == nursingChoice;
    final staff = departmentId == null
        ? null
        : nursing
        ? ref.watch(deskNursesProvider)
        : ref.watch(departmentStaffProvider(departmentId));
    return Padding(
      padding: EdgeInsets.only(
        left: Space.md,
        right: Space.md,
        top: Space.md,
        bottom: MediaQuery.viewInsetsOf(context).bottom + Space.md,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ReadableLabel(
              t('Edit appointment', 'تعديل الموعد'),
              style: theme.textTheme.titleLarge,
            ),
            ReadableLabel(
              '${t('Now', 'الحالي')}: ${fmtDate(visit.slotStart)} '
              '${deskTime(visit.slotStart)}',
            ),
            const SizedBox(height: Space.sm),
            departments.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text(staffFailureText(e)),
              data: (list) => DropdownButtonFormField<String>(
                key: ValueKey('desk-edit-department-$home'),
                initialValue: nursing || list.any((d) => d.id == departmentId)
                    ? departmentId
                    : null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: t('Clinic / department', 'العيادة / القسم'),
                ),
                items: [
                  for (final d in list)
                    DropdownMenuItem(value: d.id, child: Text(d.name)),
                  DropdownMenuItem(
                    value: nursingChoice,
                    child: Text(t('Nursing', 'التمريض')),
                  ),
                ],
                onChanged: (v) => setState(() {
                  _pickedDepartment = v;
                  _staffId = v == home ? visit.staffId : null;
                  _loadSlots();
                }),
              ),
            ),
            if (staff != null) ...[
              const SizedBox(height: Space.sm),
              staff.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text(staffFailureText(e)),
                data: (list) {
                  final bookable = [
                    for (final s in list)
                      if ((nursing || s.takesAppointments) && s.user.isActive)
                        s,
                  ];
                  final selected = bookable.any((s) => s.id == _staffId)
                      ? _staffId
                      : null;
                  return DropdownButtonFormField<String>(
                    // Rebuilt when the department changes the list.
                    key: ValueKey('desk-edit-clinician-$departmentId'),
                    initialValue: selected,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: nursing
                          ? t('Nurse', 'الممرض')
                          : t('Clinician', 'الطبيب'),
                    ),
                    items: [
                      for (final s in bookable)
                        DropdownMenuItem(
                          value: s.id,
                          child: Text(staffDisplayName(s.fullName, s.jobTitle)),
                        ),
                    ],
                    onChanged: (v) => setState(() {
                      _staffId = v;
                      _loadSlots();
                    }),
                  );
                },
              ),
            ],
            if (_staffId != null) ...[
              const SizedBox(height: Space.sm),
              OutlinedButton.icon(
                icon: const Icon(Icons.event_outlined),
                label: Text(fmtDate(_day)),
                onPressed: _busy
                    ? null
                    : () async {
                        final now = DateTime.now();
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _day,
                          firstDate: DateTime(now.year, now.month, now.day),
                          lastDate: now.add(const Duration(days: 365)),
                        );
                        if (picked != null && mounted) {
                          setState(() {
                            _day = picked;
                            _loadSlots();
                          });
                        }
                      },
              ),
              const SizedBox(height: Space.xs),
              if (_sameClinician)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ChoiceChip(
                    key: const ValueKey('desk-edit-keep-time'),
                    label: Text(t('Keep current time', 'إبقاء الوقت الحالي')),
                    selected: _slot == null,
                    onSelected: (_) => setState(() => _slot = null),
                  ),
                ),
              FutureBuilder<Result<List<OpenSlot>>>(
                future: _slots,
                builder: (context, snap) {
                  if (!snap.hasData) return const LinearProgressIndicator();
                  return switch (snap.data!) {
                    Err(:final failure) => Text(failure.message),
                    Ok(:final value) when value.isEmpty => Text(
                      t(
                        'No open times on this day. Choose another day.',
                        'لا توجد أوقات متاحة في هذا اليوم. اختر يوماً آخر.',
                      ),
                    ),
                    Ok(:final value) => Wrap(
                      spacing: Space.xs,
                      runSpacing: Space.xs,
                      children: [
                        for (final s in value.take(24))
                          ChoiceChip(
                            label: Text(
                              '${fmtTime(s.start)}–${fmtTime(s.end)}',
                            ),
                            selected: _slot?.start == s.start,
                            onSelected: (_) => setState(() => _slot = s),
                          ),
                      ],
                    ),
                  };
                },
              ),
            ],
            const SizedBox(height: Space.sm),
            DropdownButtonFormField<VisitType>(
              initialValue: _visitType,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: t('Visit type', 'نوع الزيارة'),
              ),
              items: [
                for (final v in VisitType.values)
                  DropdownMenuItem(value: v, child: Text(visitTypeLabel(v))),
              ],
              onChanged: (v) => setState(() => _visitType = v ?? _visitType),
            ),
            const SizedBox(height: Space.sm),
            TextField(
              key: const ValueKey('desk-edit-reason'),
              controller: _reason,
              maxLength: 500,
              decoration: InputDecoration(labelText: t('Reason', 'السبب')),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _checked,
              onChanged: _busy
                  ? null
                  : (v) => setState(() => _checked = v ?? false),
              title: ReadableLabel(
                t(
                  'Patient identity and appointment verified',
                  'تم التحقق من هوية المريض والموعد',
                ),
              ),
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            const SizedBox(height: Space.sm),
            PrimaryActionButton(
              key: const ValueKey('desk-edit-save'),
              label: t('Save changes', 'حفظ التغييرات'),
              busy: _busy,
              onPressed: _ready ? () => unawaited(_save()) : null,
            ),
          ],
        ),
      ),
    );
  }
}
