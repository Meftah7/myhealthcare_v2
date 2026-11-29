/// The staff Chat tab — one list of the conversations this person may see:
/// patient threads for clinicians (the care-message relationship rules) and
/// staff-to-staff team conversations for every role (membership rules). Both
/// come from the existing repositories; nothing here widens who can talk to
/// whom.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/theme.dart';
import '../../../core/presentation/app_scaffold.dart';
import '../../../core/ui/patient/patient_components.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/enums.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/application/session.dart';
import '../../care/application/care_providers.dart';
import '../../care/presentation/thread_list.dart';
import '../../tasks/presentation/task_detail_screen.dart' show workText;
import '../../workforce/role_navigation.dart' show currentStaffRoleProvider;
import '../../workforce/workforce_repository.dart';
import '../../workspace/workspace_widgets.dart' show rows;
import 'staff_home.dart';
import 'staff_top_actions.dart';

enum StaffConversationKind { patient, team }

/// One row of the Chat list, whichever repository it came from.
class StaffConversation {
  const StaffConversation({
    required this.kind,
    required this.name,
    required this.route,
    required this.unread,
    required this.at,
    this.latest,
    this.mine = false,
    this.order = 0,
  });

  final StaffConversationKind kind;
  final String name;

  final String? latest;
  final DateTime at;
  final bool mine;
  final int order;
  final int unread;

  /// The thread under the Chat tab — the same route from Home and from Chat.
  final String route;
}

bool _hasPatientThreads(StaffRole? role) =>
    role == StaffRole.doctor ||
    role == StaffRole.dentist ||
    role == StaffRole.nurse;

final _sourcesProvider = Provider((ref) {
  final role = ref.watch(currentStaffRoleProvider);
  return (
    team: ref.watch(workforceDataProvider('conversations')),
    patients: _hasPatientThreads(role)
        ? ref.watch(staffThreadsProvider)
        : const AsyncValue<List<CareThread>>.data([]),
  );
});

/// Merge successful sources even while the other source is unavailable.
final staffConversationsProvider =
    Provider<AsyncValue<List<StaffConversation>>>((ref) {
      final me = ref.watch(currentUserProvider)?.id;
      if (me == null) return const AsyncValue.data([]);
      final (:team, :patients) = ref.watch(_sourcesProvider);
      final teamData = team.unwrapPrevious().valueOrNull;
      final patientData = patients.unwrapPrevious().valueOrNull;
      if (teamData == null && patientData == null) {
        if (team.hasError) {
          return AsyncValue.error(team.error!, team.stackTrace!);
        }
        if (patients.hasError) {
          return AsyncValue.error(patients.error!, patients.stackTrace!);
        }
        return const AsyncValue.loading();
      }
      final list =
          <StaffConversation>[
            for (final t in patientData ?? const <CareThread>[])
              StaffConversation(
                kind: StaffConversationKind.patient,
                name: t.counterpartName,
                latest: t.lastMessage.body,
                mine: t.lastMessage.fromStaff,
                at: t.lastMessage.sentAt,
                unread: t.unreadForStaff,
                route: AppRoutes.staffInboxThread(
                  t.patientId,
                  name: t.counterpartName,
                  ownerId: t.staffId == me ? null : t.staffId,
                ),
              ),
            if (teamData != null)
              for (final row in rows(teamData['rows']))
                if (row['latest_at'] != null)
                  StaffConversation(
                    kind: StaffConversationKind.team,
                    name: row['peer_name'] as String? ?? '',
                    latest: row['latest_message'] as String?,
                    mine: row['latest_sender_id'] == me,
                    at: DateTime.fromMillisecondsSinceEpoch(
                      (row['latest_at_ms'] as num?)?.toInt() ??
                          (row['latest_at'] as num).toInt() * 1000,
                    ),
                    order: (row['latest_order'] as num?)?.toInt() ?? 0,
                    unread: (row['unread'] as num? ?? 0).toInt(),
                    route: AppRoutes.staffTeamThread(row['id'] as String),
                  ),
          ]..sort((a, b) {
            final newest = b.at.compareTo(a.at);
            return newest != 0 ? newest : b.order.compareTo(a.order);
          });
      return AsyncValue.data(list);
    });

/// Total unread across both sources, or null while unknown.
final staffChatUnreadProvider = Provider<int?>(
  (ref) => ref
      .watch(staffConversationsProvider)
      .valueOrNull
      ?.fold<int>(0, (sum, c) => sum + c.unread),
);

enum StaffChatFilter { all, unread, patients, team }

/// Kept across tab switches for the signed-in member.
final staffChatFilterProvider = StateProvider<StaffChatFilter>((ref) {
  ref.watch(currentUserProvider.select((user) => user?.id));
  return StaffChatFilter.all;
});
final staffChatQueryProvider = StateProvider<String>((ref) {
  ref.watch(currentUserProvider.select((user) => user?.id));
  return '';
});

void _refresh(WidgetRef ref) {
  ref
    ..invalidate(workforceDataProvider('conversations'))
    ..invalidate(staffThreadsProvider);
}

class StaffChatScreen extends ConsumerStatefulWidget {
  const StaffChatScreen({super.key});

  @override
  ConsumerState<StaffChatScreen> createState() => _StaffChatScreenState();
}

class _StaffChatScreenState extends ConsumerState<StaffChatScreen> {
  late final _query = TextEditingController(
    text: ref.read(staffChatQueryProvider),
  );

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String ar) => workText(context, en, ar);
    final role = ref.watch(currentStaffRoleProvider);
    final filter = ref.watch(staffChatFilterProvider);
    final query = ref.watch(staffChatQueryProvider).trim().toLowerCase();
    final conversations = ref.watch(staffConversationsProvider);
    final filters = [
      (StaffChatFilter.all, t('All', 'الكل')),
      (StaffChatFilter.unread, t('Unread', 'غير المقروءة')),
      if (_hasPatientThreads(role))
        (StaffChatFilter.patients, t('Patients', 'المرضى')),
      (StaffChatFilter.team, t('Team', 'الفريق')),
    ];
    final all = conversations.valueOrNull ?? const <StaffConversation>[];
    final shown = [
      for (final c in all)
        if ((filter != StaffChatFilter.unread || c.unread > 0) &&
            (filter != StaffChatFilter.patients ||
                c.kind == StaffConversationKind.patient) &&
            (filter != StaffChatFilter.team ||
                c.kind == StaffConversationKind.team) &&
            (query.isEmpty ||
                c.name.toLowerCase().contains(query) ||
                (c.latest ?? '').toLowerCase().contains(query)))
          c,
    ];
    final status = _sourceStatus(context, ref);
    return AppScaffold(
      title: t('Chat', 'المحادثات'),
      actions: const [StaffTopActions()],
      centerBody: false,
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('staff-chat-new'),
        heroTag: 'staff-messages-fab',
        onPressed: () => unawaited(context.push(AppRoutes.staffTeamDirectory)),
        icon: const Icon(Icons.edit_outlined),
        label: Text(t('Message a colleague', 'راسل زميلاً')),
      ),
      body: ConversationList(
        onRefresh: () async => _refresh(ref),
        controls: [
          TextField(
            key: const ValueKey('staff-chat-search'),
            controller: _query,
            textInputAction: TextInputAction.search,
            onChanged: (v) =>
                ref.read(staffChatQueryProvider.notifier).state = v,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: t('Search conversations', 'ابحث في المحادثات'),
            ),
          ),
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xs,
            children: [
              for (final (value, label) in filters)
                ChoiceChip(
                  key: ValueKey('staff-chat-filter-${value.name}'),
                  label: Text(label),
                  selected: filter == value,
                  onSelected: (_) =>
                      ref.read(staffChatFilterProvider.notifier).state = value,
                ),
            ],
          ),
          const SizedBox(height: Space.sm),
        ],
        status:
            status ??
            (shown.isEmpty
                ? PatientStateView(
                    kind: PatientStateKind.empty,
                    icon: Icons.chat_bubble_outline,
                    title: AppLocalizations.of(context)!.paNoConversationsTitle,
                    message:
                        all.isEmpty &&
                            filter != StaffChatFilter.unread &&
                            query.isEmpty
                        ? t(
                            'Message a colleague to begin.',
                            'راسل زميلاً للبدء.',
                          )
                        : filter == StaffChatFilter.unread && query.isEmpty
                        ? t(
                            'No unread conversations.',
                            'لا توجد محادثات غير مقروءة.',
                          )
                        : t(
                            'No conversations match.',
                            'لا توجد محادثات مطابقة.',
                          ),
                  )
                : null),
        items: [
          for (final c in shown)
            StaffConversationRow(
              conversation: c,
              onTap: () => unawaited(context.push(c.route)),
            ),
        ],
      ),
    );
  }
}

Widget? _sourceStatus(BuildContext context, WidgetRef ref) {
  String t(String en, String ar) => workText(context, en, ar);
  final (:team, :patients) = ref.watch(_sourcesProvider);
  final retryTeam = team.hasError;
  final retryPatients = patients.hasError;
  if (retryTeam || retryPatients) {
    return PatientStateView(
      kind: PatientStateKind.error,
      message: retryTeam && retryPatients
          ? t('Conversations could not be loaded.', 'تعذّر تحميل المحادثات.')
          : retryTeam
          ? t(
              'Team conversations could not be loaded.',
              'تعذّر تحميل محادثات الفريق.',
            )
          : t(
              'Patient conversations could not be loaded.',
              'تعذّر تحميل محادثات المرضى.',
            ),
      actionLabel: t('Retry', 'إعادة المحاولة'),
      onAction: () {
        if (retryTeam) ref.invalidate(workforceDataProvider('conversations'));
        if (retryPatients) ref.invalidate(staffThreadsProvider);
      },
    );
  }
  if (team.unwrapPrevious().isLoading || patients.unwrapPrevious().isLoading) {
    return const PatientStateView(kind: PatientStateKind.loading);
  }
  return null;
}

class StaffConversationRow extends StatelessWidget {
  const StaffConversationRow({
    required this.conversation,
    required this.onTap,
    super.key,
  });

  final StaffConversation conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ConversationTile(
    name: conversation.name,
    preview: conversation.latest,
    at: conversation.at,
    mine: conversation.mine,
    unread: conversation.unread,
    onTap: onTap,
  );
}

/// Home's unread panel: up to three unread conversations. Opens the same
/// thread, under the Chat tab, that the Chat list opens.
class StaffUnreadConversations extends ConsumerWidget {
  const StaffUnreadConversations({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String t(String en, String ar) => workText(context, en, ar);
    final conversations = ref.watch(staffConversationsProvider);
    final status = _sourceStatus(context, ref);
    final unread = [
      for (final c in conversations.valueOrNull ?? const <StaffConversation>[])
        if (c.unread > 0) c,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(
          t('Unread conversations', 'محادثات غير مقروءة'),
          actionLabel: t('Open Chat', 'فتح المحادثات'),
          onAction: () => context.go(AppRoutes.staffChat),
        ),
        ?status,
        if (unread.isEmpty && status == null)
          StaffListCard(
            emptyIcon: Icons.mark_chat_read_outlined,
            emptyMessage: t(
              'No unread conversations.',
              'لا توجد محادثات غير مقروءة.',
            ),
            children: const [],
          ),
        for (final (i, c) in unread.take(3).indexed) ...[
          if (i > 0) const SizedBox(height: Space.sm),
          StaffConversationRow(
            key: ValueKey('home-unread-${c.route}'),
            conversation: c,
            onTap: () => context.go(c.route),
          ),
        ],
      ],
    );
  }
}
