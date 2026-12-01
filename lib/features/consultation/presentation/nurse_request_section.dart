/// In an open visit: send the patient to a nurse, and read what the nurse
/// recorded when they come back.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shared_mode.dart';
import '../../../app/theme/theme.dart';
import '../../../core/presentation/app_card.dart';
import '../../../core/presentation/readable_label.dart';
import '../../../core/result.dart';
import '../../../core/ui/patient/patient_components.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/enums.dart';
import '../../../domain/nurse_request.dart';
import '../../tasks/presentation/task_detail_screen.dart' show workText;
import '../../workforce/workforce_repository.dart';
import '../../workspace/workspace_repository.dart' show WorkspaceData;
import '../../workspace/workspace_widgets.dart' show rows;

/// The nursing records of one visit.
final visitIntakesProvider = Provider.autoDispose
    .family<List<WorkspaceData>, String>((ref, appointmentId) {
      final data = ref.watch(workforceDataProvider('intakes')).valueOrNull;
      return [
        for (final row in rows(data?['rows']))
          if (row['appointment_id'] == appointmentId) row,
      ];
    });

/// True while a nurse hasn't answered the doctor's request.
final patientWithNurseProvider = Provider.autoDispose.family<bool, String>(
  (ref, appointmentId) => ref
      .watch(visitIntakesProvider(appointmentId))
      .any(
        (row) =>
            row['status'] == 'pending' &&
            splitIntakeNote(row['observation_note'] as String?).request != null,
      ),
);

class NurseRequestSection extends ConsumerStatefulWidget {
  const NurseRequestSection({required this.appointment, super.key});
  final Appointment appointment;

  @override
  ConsumerState<NurseRequestSection> createState() => _NurseRequestState();
}

class _NurseRequestState extends ConsumerState<NurseRequestSection> {
  bool _busy = false;
  String? _error;

  Future<void> _cancel(String intakeId) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await Result.guardAsync(
      () => ref.read(workforceRepositoryProvider).cancelNurseRequest(intakeId),
    );
    if (!mounted) return;
    ref.invalidate(workforceDataProvider('intakes'));
    setState(() {
      _busy = false;
      _error = result.failureOrNull?.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    // The shared server has no nurse requests yet.
    if (ref.watch(sharedModeProvider)) return const SizedBox.shrink();
    String t(String en, String ar) => workText(context, en, ar);
    final theme = Theme.of(context);
    final id = widget.appointment.id;
    final intakes = ref.watch(visitIntakesProvider(id));
    final waiting = ref.watch(patientWithNurseProvider(id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in intakes)
          if (splitIntakeNote(row['observation_note'] as String?)
              case final parts
              when row['status'] == 'completed' || parts.request != null)
            Padding(
              padding: const EdgeInsets.only(top: Space.xs),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ReadableLabel(
                      '${row['status'] == 'pending'
                          ? t('With the nurse', 'لدى الممرض')
                          : parts.request == null
                          ? t('Nurse record', 'سجل التمريض')
                          : t('Back from the nurse', 'عاد من الممرض')}'
                      '${row['nurse_name'] == null ? '' : ' · ${row['nurse_name']}'}',
                      style: theme.textTheme.titleMedium,
                    ),
                    if (parts.request case final request?)
                      ReadableLabel('${t('You asked', 'طلبك')}: $request'),
                    if (row['status'] == 'completed') ...[
                      if (_readings(context, row) case final readings
                          when readings.isNotEmpty)
                        ReadableLabel(readings),
                      if (parts.note.isNotEmpty)
                        ReadableLabel(
                          '${t('Nurse note', 'ملاحظة الممرض')}: ${parts.note}',
                        ),
                    ] else
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(
                          key: const ValueKey('nurse-request-cancel'),
                          onPressed: _busy
                              ? null
                              : () => unawaited(_cancel(row['id'] as String)),
                          child: Text(t('Cancel request', 'إلغاء الطلب')),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        if (_error != null)
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        if (!waiting)
          Padding(
            padding: const EdgeInsets.only(top: Space.xs),
            child: OutlinedButton.icon(
              key: const ValueKey('consultation-send-to-nurse'),
              icon: const Icon(Icons.monitor_heart_outlined),
              label: Text(t('Send to nurse', 'إرسال إلى الممرض')),
              onPressed: () => unawaited(
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  showDragHandle: true,
                  builder: (_) => SendToNurseSheet(appointmentId: id),
                ),
              ),
            ),
          ),
      ],
    );
  }

  String _readings(BuildContext context, WorkspaceData row) {
    String t(String en, String ar) => workText(context, en, ar);
    return [
      if (row['temp_c'] != null)
        '${t('Temperature', 'الحرارة')} ${row['temp_c']} °C',
      if (row['systolic'] != null)
        '${t('Blood pressure', 'ضغط الدم')} ${row['systolic']}/${row['diastolic']}',
      if (row['heart_rate'] != null)
        '${t('Pulse', 'النبض')} ${row['heart_rate']}',
      if (row['spo2'] != null) '${t('Oxygen', 'الأكسجين')} ${row['spo2']}%',
      if (row['weight_kg'] != null)
        '${t('Weight', 'الوزن')} ${row['weight_kg']} kg',
      if (row['glucose'] != null)
        '${t('Glucose', 'السكر')} ${row['glucose']} mmol/L',
    ].join(' · ');
  }
}

class SendToNurseSheet extends ConsumerStatefulWidget {
  const SendToNurseSheet({required this.appointmentId, super.key});
  final String appointmentId;

  @override
  ConsumerState<SendToNurseSheet> createState() => _SendToNurseState();
}

class _SendToNurseState extends ConsumerState<SendToNurseSheet> {
  final _request = TextEditingController();
  String? _nurseId;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _request.dispose();
    super.dispose();
  }

  bool get _ready =>
      !_busy && _nurseId != null && _request.text.trim().isNotEmpty;

  Future<void> _send() async {
    if (!_ready) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await Result.guardAsync(
      () => ref
          .read(workforceRepositoryProvider)
          .sendToNurse(widget.appointmentId, _nurseId!, _request.text),
    );
    if (!mounted) return;
    if (result.isOk) {
      ref.invalidate(workforceDataProvider('intakes'));
      Navigator.pop(context);
      return;
    }
    setState(() {
      _busy = false;
      _error = result.failureOrNull?.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String ar) => workText(context, en, ar);
    final theme = Theme.of(context);
    final directory = ref.watch(workforceDataProvider('directory'));
    final nurses = [
      for (final p in rows(directory.valueOrNull?['rows']))
        if (StaffRole.parse(p['role'] as String?) == StaffRole.nurse) p,
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.md,
        0,
        Space.md,
        MediaQuery.viewInsetsOf(context).bottom + Space.md,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ReadableLabel(
              t('Send to nurse', 'إرسال إلى الممرض'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: Space.sm),
            if (!directory.hasValue)
              const LinearProgressIndicator()
            else
              DropdownButtonFormField<String>(
                key: const ValueKey('send-nurse-picker'),
                initialValue: _nurseId,
                isExpanded: true,
                decoration: InputDecoration(labelText: t('Nurse', 'الممرض')),
                items: [
                  for (final n in nurses)
                    DropdownMenuItem(
                      value: n['id'] as String,
                      child: Text('${n['name']}'),
                    ),
                ],
                onChanged: (v) => setState(() => _nurseId = v),
              ),
            const SizedBox(height: Space.sm),
            TextField(
              key: const ValueKey('send-nurse-request'),
              controller: _request,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: t('What is needed', 'المطلوب'),
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            const SizedBox(height: Space.sm),
            PrimaryActionButton(
              key: const ValueKey('send-nurse-confirm'),
              label: t('Send', 'إرسال'),
              busy: _busy,
              onPressed: _ready ? () => unawaited(_send()) : null,
            ),
          ],
        ),
      ),
    );
  }
}
