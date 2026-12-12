library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme.dart';
import '../../../core/di.dart';
import '../../../core/presentation/feedback.dart';
import '../../../core/presentation/readable_label.dart';
import '../../../core/result.dart';
import '../../../core/ui/patient/patient_components.dart';
import '../../../core/utils/format.dart';
import '../../../data/db/app_database.dart' show UserRow;
import '../../../data/repositories/task_workflow.dart';
import '../../../domain/entities/patient.dart';
import '../../../domain/entities/staff_task.dart';
import '../../../domain/enums.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/application/session.dart';
import '../../staff_dashboard/application/staff_providers.dart';
import 'task_detail_screen.dart';

final ownTaskNoteProvider = FutureProvider.autoDispose.family<String, String>((
  ref,
  id,
) async {
  ref.watch(staffWorkProvider);
  final actor = ref.watch(currentUserProvider)!.id;
  final note = await ref
      .watch(taskRepositoryProvider)
      .ownNote(id: id, staffId: actor);
  return note.valueOrNull ?? '';
});

final ownTaskColleaguesProvider = FutureProvider.autoDispose(
  (ref) => ref
      .watch(taskWorkflowProvider)
      .recipients(ref.watch(currentUserProvider)!.id),
);

Future<void> showOwnTaskSheet(BuildContext context, {StaffTask? task}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => OwnTaskSheet(task: task),
    );

Future<void> removeOwnTask(
  BuildContext context,
  WidgetRef ref,
  StaffTask task,
) async {
  final sure = await showWorkDialog<bool>(
    context,
    builder: (c) => AlertDialog(
      title: Text(workText(c, 'Remove this task?', 'إزالة هذه المهمة؟')),
      content: Text(task.title),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text(workText(c, 'Cancel', 'إلغاء')),
        ),
        FilledButton(
          key: const ValueKey('own-task-remove-confirm'),
          onPressed: () => Navigator.pop(c, true),
          child: Text(workText(c, 'Remove', 'إزالة')),
        ),
      ],
    ),
  );
  if (sure != true || !context.mounted) return;
  final result = await ref
      .read(taskRepositoryProvider)
      .removeOwn(
        id: task.id,
        staffId: ref.read(currentUserProvider)!.id,
        expectedVersion: task.version,
      );
  ref.invalidate(staffTasksProvider);
  if (context.mounted) showMutationFeedback(context, result);
}

class OwnTaskSheet extends ConsumerStatefulWidget {
  const OwnTaskSheet({this.task, super.key});

  final StaffTask? task;

  @override
  ConsumerState<OwnTaskSheet> createState() => _OwnTaskState();
}

class _OwnTaskState extends ConsumerState<OwnTaskSheet> {
  late final _title = TextEditingController(text: widget.task?.title ?? '');
  final _note = TextEditingController();
  late DateTime? _due = widget.task?.dueAt;
  late WorkPriority _priority = widget.task?.priority ?? WorkPriority.routine;

  late bool _loading = widget.task != null;
  bool _busy = false;
  String? _error;
  String? _patient;
  String? _colleague;

  @override
  void initState() {
    super.initState();
    if (widget.task != null) unawaited(_loadNote());
  }

  Future<void> _loadNote() async {
    final result = await ref
        .read(taskRepositoryProvider)
        .ownNote(
          id: widget.task!.id,
          staffId: ref.read(currentUserProvider)!.id,
        );
    if (!mounted) return;
    setState(() {
      switch (result) {
        case Ok(:final value):
          _note.text = value;
          _loading = false;
        case Err(:final failure):
          _error = failure.message;
      }
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = _due ?? today;
    final day = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: current.isBefore(today) ? current : today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: _due == null
          ? const TimeOfDay(hour: 17, minute: 0)
          : TimeOfDay.fromDateTime(_due!),
    );
    if (time == null || !mounted) return;
    setState(
      () =>
          _due = DateTime(day.year, day.month, day.day, time.hour, time.minute),
    );
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final actor = ref.read(currentUserProvider)!.id;
    final colleague = _colleague;
    final workflow = ref.read(taskWorkflowProvider);
    final messenger = ScaffoldMessenger.of(context);
    final offerFailed = workText(
      context,
      'Task saved, but it could not be sent to your colleague.',
      'تم حفظ المهمة، لكن تعذر إرسالها إلى الزميل.',
    );
    final result = await ref
        .read(taskRepositoryProvider)
        .saveOwn(
          id: widget.task?.id,
          staffId: actor,
          patientId: _patient,
          title: _title.text,
          priority: _priority,
          dueAt: _due,
          note: _note.text,
          expectedVersion: widget.task?.version,
        );
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        if (colleague != null) {
          final sent = await Result.guardAsync(
            () async => workflow.offer(
              actor: actor,
              tasks: {
                value: (await workflow.context(value, actor)).task.version,
              },
              recipient: colleague,
              reason: _note.text.trim().isEmpty ? _title.text : _note.text,
              expires: DateTime.now().add(const Duration(hours: 24)),
            ),
          );
          if (sent.isErr) {
            messenger.showSnackBar(SnackBar(content: Text(offerFailed)));
          }
        }
        if (!mounted) return;
        ref.invalidate(staffTasksProvider);
        Navigator.pop(context);
      case Err(:final failure):
        setState(() {
          _busy = false;
          _error = failure.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    String s(String en, String ar) => workText(context, en, ar);
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final ready = !_loading && !_busy && _title.text.trim().isNotEmpty;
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
              widget.task == null
                  ? s('Add task', 'إضافة مهمة')
                  : s('Edit task', 'تعديل المهمة'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: Space.sm),
            TextField(
              key: const ValueKey('own-task-title'),
              controller: _title,
              maxLength: 200,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: s('Title', 'العنوان')),
            ),
            if (widget.task == null) ...[
              DropdownButtonFormField<String>(
                key: const ValueKey('own-task-patient'),
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: s('Patient (optional)', 'المريض (اختياري)'),
                ),
                items: [
                  for (final p
                      in ref.watch(staffPanelProvider).valueOrNull ??
                          const <Patient>[])
                    DropdownMenuItem(value: p.id, child: Text(p.fullName)),
                ],
                onChanged: (v) => _patient = v,
              ),
              const SizedBox(height: Space.sm),
              DropdownButtonFormField<String>(
                key: const ValueKey('own-task-colleague'),
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: s(
                    'Send to colleague (optional)',
                    'إرسال إلى زميل (اختياري)',
                  ),
                  helperText: s(
                    'They must accept it. Cover lasts 24 hours.',
                    'يجب أن يقبلها. تستمر التغطية 24 ساعة.',
                  ),
                ),
                items: [
                  for (final p
                      in ref.watch(ownTaskColleaguesProvider).valueOrNull ??
                          const <UserRow>[])
                    DropdownMenuItem(value: p.id, child: Text(p.fullName)),
                ],
                onChanged: (v) => _colleague = v,
              ),
              const SizedBox(height: Space.sm),
            ],
            const SizedBox(height: Space.xs),
            OutlinedButton.icon(
              key: const ValueKey('own-task-deadline'),
              icon: const Icon(Icons.event_outlined),
              label: Text(
                _due == null
                    ? s('Deadline (optional)', 'الموعد النهائي (اختياري)')
                    : '${s('Deadline', 'الموعد النهائي')}: '
                          '${fmtDateTime(_due!)}',
              ),
              onPressed: _busy ? null : () => unawaited(_pickDeadline()),
            ),
            if (_due != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: _busy ? null : () => setState(() => _due = null),
                  child: Text(s('Remove deadline', 'إزالة الموعد النهائي')),
                ),
              ),
            const SizedBox(height: Space.sm),
            DropdownButtonFormField<WorkPriority>(
              initialValue: _priority,
              isExpanded: true,
              decoration: InputDecoration(labelText: s('Priority', 'الأولوية')),
              items: [
                for (final p in WorkPriority.values)
                  DropdownMenuItem(
                    value: p,
                    child: Text(switch (p) {
                      WorkPriority.routine => t.workPriorityRoutine,
                      WorkPriority.priority => t.workPriorityPriority,
                      WorkPriority.urgent => t.workPriorityUrgent,
                    }),
                  ),
              ],
              onChanged: (v) => setState(() => _priority = v ?? _priority),
            ),
            const SizedBox(height: Space.sm),
            TextField(
              key: const ValueKey('own-task-note'),
              controller: _note,
              enabled: !_loading,
              minLines: 2,
              maxLines: 5,
              maxLength: 2000,
              decoration: InputDecoration(
                labelText: s('Note (optional)', 'ملاحظة (اختياري)'),
              ),
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            const SizedBox(height: Space.sm),
            PrimaryActionButton(
              key: const ValueKey('own-task-save'),
              label: s('Save', 'حفظ'),
              busy: _busy,
              onPressed: ready ? () => unawaited(_save()) : null,
            ),
          ],
        ),
      ),
    );
  }
}
