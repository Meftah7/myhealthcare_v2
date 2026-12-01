/// Staff's own to-dos: add, edit and remove.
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
  // A saved change refreshes the note too.
  ref.watch(staffWorkProvider);
  final actor = ref.watch(currentUserProvider)!.id;
  final note = await ref
      .watch(taskRepositoryProvider)
      .ownNote(id: id, staffId: actor);
  return note.valueOrNull ?? '';
});

Future<void> showOwnTaskSheet(BuildContext context, {StaffTask? task}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => OwnTaskSheet(task: task),
    );

/// Asks first, then takes the to-do off the staff member's lists.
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

  /// Null adds a new to-do.
  final StaffTask? task;

  @override
  ConsumerState<OwnTaskSheet> createState() => _OwnTaskState();
}

class _OwnTaskState extends ConsumerState<OwnTaskSheet> {
  late final _title = TextEditingController(text: widget.task?.title ?? '');
  final _note = TextEditingController();
  late DateTime? _due = widget.task?.dueAt;
  late WorkPriority _priority = widget.task?.priority ?? WorkPriority.routine;

  /// Saving waits for the old note, so an edit can't wipe it.
  late bool _loading = widget.task != null;
  bool _busy = false;
  String? _error;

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
    final result = await ref
        .read(taskRepositoryProvider)
        .saveOwn(
          id: widget.task?.id,
          staffId: ref.read(currentUserProvider)!.id,
          title: _title.text,
          priority: _priority,
          dueAt: _due,
          note: _note.text,
          expectedVersion: widget.task?.version,
        );
    if (!mounted) return;
    switch (result) {
      case Ok():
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
