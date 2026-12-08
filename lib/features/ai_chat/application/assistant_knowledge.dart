library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/router.dart';
import '../../../domain/entities/entities.dart';
import '../../../domain/enums.dart';
import '../../../domain/identity/permissions.dart';
import '../../auth/application/session.dart';
import '../../staff_dashboard/application/staff_providers.dart';

const assistantKnowledgeAsset = 'assets/ai/myhealth_ai_knowledge.json';

String assistantRoleName(UserRole role) => switch (role) {
  UserRole.patient => 'patient',
  UserRole.staff => 'staff',
  UserRole.admin => 'admin',
};

class AssistantTarget {
  const AssistantTarget({
    required this.id,
    required this.route,
    required this.roles,
    required this.labelEn,
    required this.labelAr,
    required this.icon,
    this.staffRoles,
    this.permission,
  });

  final String id;

  final String route;
  final Set<String> roles;
  final Set<StaffRole>? staffRoles;
  final Permission? permission;
  final String labelEn;
  final String labelAr;
  final String icon;

  String label({required bool arabic}) => arabic ? labelAr : labelEn;

  IconData get iconData => _icons[icon] ?? Icons.open_in_new;
}

const _icons = <String, IconData>{
  'login': Icons.login,
  'person_add': Icons.person_add_alt,
  'lock_reset': Icons.lock_reset,
  'policy': Icons.policy_outlined,
  'privacy': Icons.privacy_tip_outlined,
  'home': Icons.home_outlined,
  'calendar': Icons.calendar_month_outlined,
  'event_available': Icons.event_available_outlined,
  'clinic': Icons.local_hospital_outlined,
  'doctor': Icons.medical_services_outlined,
  'specialty': Icons.category_outlined,
  'folder': Icons.folder_outlined,
  'medication': Icons.medication_outlined,
  'imaging': Icons.image_outlined,
  'allergy': Icons.warning_amber_outlined,
  'document': Icons.assignment_outlined,
  'chat': Icons.forum_outlined,
  'services': Icons.grid_view_outlined,
  'notifications': Icons.notifications_none,
  'payments': Icons.receipt_long_outlined,
  'vitals': Icons.monitor_heart_outlined,
  'summary': Icons.summarize_outlined,
  'nutrition': Icons.restaurant_outlined,
  'home_visit': Icons.add_home_outlined,
  'calculate': Icons.calculate_outlined,
  'convert': Icons.swap_horiz,
  'emergency': Icons.emergency_outlined,
  'help': Icons.help_outline,
  'account': Icons.account_circle_outlined,
  'health': Icons.health_and_safety_outlined,
  'tune': Icons.tune,
  'family': Icons.family_restroom_outlined,
  'patients': Icons.person_search_outlined,
  'groups': Icons.groups_outlined,
  'tasks': Icons.assignment_outlined,
  'swap': Icons.swap_horiz,
  'work_history': Icons.work_history_outlined,
  'settings': Icons.settings_outlined,
  'history': Icons.history_outlined,
  'insights': Icons.insights_outlined,
  'search': Icons.search,
  'work': Icons.work_outline,
  'manage_accounts': Icons.manage_accounts_outlined,
  'apartment': Icons.apartment_outlined,
  'room': Icons.meeting_room_outlined,
  'backup': Icons.backup_outlined,
  'fact_check': Icons.fact_check_outlined,
  'ai': Icons.auto_awesome_outlined,
  'schedule': Icons.schedule_outlined,
  'feedback': Icons.feedback_outlined,
};

class AssistantKnowledge {
  AssistantKnowledge._(this.revision, this.targets);

  factory AssistantKnowledge.fromJson(Map<String, Object?> json) {
    final targets = <String, AssistantTarget>{};
    for (final raw in (json['navigation_routes'] as List? ?? const [])) {
      if (raw is! Map) continue;
      final id = raw['id'];
      final route = raw['route'];
      final label = raw['label'];
      if (id is! String ||
          route is! String ||
          !route.startsWith('/') ||
          route.startsWith('//') ||
          route.contains(':') ||
          label is! Map ||
          label['en'] is! String ||
          label['ar'] is! String) {
        continue;
      }
      final permissionName = raw['required_permission'];
      Permission? permission;
      if (permissionName != null) {
        permission = Permission.values
            .where((p) => p.name == permissionName)
            .firstOrNull;
        if (permission == null) continue;
      }
      final staffNames = raw['staff_roles'];
      Set<StaffRole>? staffRoles;
      if (staffNames is List) {
        staffRoles = {
          for (final s in staffNames)
            ...StaffRole.values.where((r) => r.name == s),
        };
        if (staffRoles.length != staffNames.length) continue;
      }
      targets[id] = AssistantTarget(
        id: id,
        route: route,
        roles: {
          for (final r in (raw['roles'] as List? ?? const []))
            if (r is String) r,
        },
        staffRoles: staffRoles,
        permission: permission,
        labelEn: label['en'] as String,
        labelAr: label['ar'] as String,
        icon: raw['icon'] is String ? raw['icon'] as String : '',
      );
    }
    return AssistantKnowledge._(
      json['revision'] is String ? json['revision'] as String : '',
      targets,
    );
  }

  final String revision;
  final Map<String, AssistantTarget> targets;

  AssistantTarget? operator [](Object? id) => targets[id];
}

final assistantKnowledgeProvider = FutureProvider<AssistantKnowledge>((
  ref,
) async {
  final bytes = await rootBundle.load(assistantKnowledgeAsset);
  final text = utf8.decode(
    bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
  );
  return AssistantKnowledge.fromJson(
    (jsonDecode(text) as Map).cast<String, Object?>(),
  );
});

final assistantStaffRoleProvider = Provider<StaffRole?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null || !user.isStaff) return null;
  return StaffRole.parse(ref.watch(staffProfileProvider).valueOrNull?.jobTitle);
});

bool canOfferAssistantTarget({
  required User? user,
  required AssistantTarget target,
  required Set<Permission> permissions,
  StaffRole? staffRole,
}) {
  if (user == null || !user.isActive) return false;
  if (!target.roles.contains(assistantRoleName(user.role))) return false;
  final staffRoles = target.staffRoles;
  if (staffRoles != null &&
      (staffRole == null || !staffRoles.contains(staffRole))) {
    return false;
  }
  if (target.permission case final p? when !permissions.contains(p)) {
    return false;
  }
  return canAccessLocation(target.route, user.role);
}

bool canOfferAssistantTargetNow(Ref ref, AssistantTarget target) =>
    canOfferAssistantTarget(
      user: ref.read(currentUserProvider),
      target: target,
      permissions: ref.read(permissionsProvider),
      staffRole: ref.read(assistantStaffRoleProvider),
    );
