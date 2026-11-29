/// "Ask your doctor" — the patient's message threads with the doctors they
/// have seen (P10-07).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/presentation/app_scaffold.dart';
import '../../../core/presentation/states.dart';
import '../../../core/ui/patient/patient_components.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/application/session.dart';
import '../../patient/presentation/patient_top_actions.dart';
import '../application/care_providers.dart';
import 'message_thread_screen.dart';
import 'thread_list.dart';

class MessagesScreen extends ConsumerWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final threads = ref.watch(patientThreadsProvider);
    final doctorsAsync = ref.watch(messageableDoctorsProvider);
    final doctors = doctorsAsync.valueOrNull ?? const [];

    return AppScaffold(
      title: t.quickActionAskDoctor,
      actions: const [PatientTopActions()],
      floatingActionButton: doctors.isEmpty
          ? null
          : FloatingActionButton.extended(
              // Unique: shell branches stay mounted side by side, so default
              // hero tags would collide when a route is pushed over them.
              heroTag: 'patient-messages-fab',
              onPressed: () => _startThread(context, doctors),
              icon: const Icon(Icons.edit_outlined),
              label: Text(t.newMessageButton),
            ),

      body: threads.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorStateView(
          message: t.couldNotLoadMessages,
          onRetry: () => ref.invalidate(patientThreadsProvider),
        ),
        data: (list) {
          if (list.isEmpty && doctorsAsync.hasError) {
            return ErrorStateView(
              message: t.couldNotLoadMessages,
              onRetry: () => ref.invalidate(messageableDoctorsProvider),
            );
          }
          return ConversationList(
            onRefresh: () async => ref.invalidate(patientThreadsProvider),
            status: list.isEmpty
                ? PatientStateView(
                    kind: PatientStateKind.empty,
                    icon: Icons.chat_bubble_outline,
                    title: t.paNoConversationsTitle,
                    message: doctors.isEmpty
                        ? t.onceSeenDoctorMessage
                        : t.noConversationsYetMessage,
                  )
                : null,
            items: [
              for (final thread in list)
                ThreadTile(
                  thread: thread,
                  viewerIsStaff: false,
                  onTap: () =>
                      _open(context, thread.staffId, thread.counterpartName),
                ),
            ],
          );
        },
      ),
      centerBody: false,
    );
  }

  Future<void> _startThread(
    BuildContext context,
    List<({String id, String name})> doctors,
  ) async {
    final chosen = await showModalBottomSheet<({String id, String name})>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final d in doctors)
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(d.name),
                onTap: () => Navigator.of(context).pop(d),
              ),
          ],
        ),
      ),
    );
    if (chosen == null || !context.mounted) return;
    _open(context, chosen.id, chosen.name);
  }

  void _open(BuildContext context, String staffId, String name) {
    final q = Uri.encodeComponent(name);
    unawaited(context.push('${AppRoutes.patientMessages}/$staffId?name=$q'));
  }
}

/// Router entry for a patient thread — the patient id comes from the session.
class PatientMessageThreadPage extends ConsumerWidget {
  const PatientMessageThreadPage({
    required this.staffId,
    this.title,
    super.key,
  });

  final String staffId;
  final String? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final doctors =
        ref.watch(messageableDoctorsProvider).valueOrNull ?? const [];
    final name =
        title ??
        doctors.where((d) => d.id == staffId).map((d) => d.name).firstOrNull ??
        AppLocalizations.of(context)!.yourDoctorFallback;

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return MessageThreadScreen(
      patientId: user.id,
      staffId: staffId,
      title: name,
      viewerIsStaff: false,
    );
  }
}

/// Router entry for a staff thread — the clinician id comes from the session.
class StaffMessageThreadPage extends ConsumerWidget {
  const StaffMessageThreadPage({
    required this.patientId,
    this.title,
    this.ownerId,
    super.key,
  });

  final String patientId;
  final String? title;

  /// Set when opening a colleague's thread this clinician covers.
  final String? ownerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final threads = ref.watch(staffThreadsProvider).valueOrNull ?? const [];
    final name =
        title ??
        threads
            .where((t) => t.patientId == patientId)
            .map((t) => t.counterpartName)
            .firstOrNull ??
        AppLocalizations.of(context)!.rolePatient;

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return MessageThreadScreen(
      patientId: patientId,
      staffId: ownerId ?? user.id,
      title: name,
      viewerIsStaff: true,
    );
  }
}
