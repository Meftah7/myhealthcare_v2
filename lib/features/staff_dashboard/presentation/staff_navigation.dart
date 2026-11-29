/// The five staff destinations and shared role labels.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';

import '../../../app/shell/app_shell.dart';
import '../../../app/theme/theme.dart';
import '../../../core/presentation/app_scaffold.dart';
import '../../../core/presentation/states.dart';
import '../../../domain/enums.dart';
import '../../../domain/identity/permissions.dart';
import '../../auth/application/session.dart';
import '../../tasks/presentation/task_detail_screen.dart' show workText;
import '../../workforce/workforce_repository.dart';
import '../../workspace/workspace_widgets.dart' show wlabel;
import '../application/staff_providers.dart';

/// Branch order of the staff shell — also the tab order.
abstract final class StaffTab {
  static const home = 0;
  static const schedule = 1;
  static const patients = 2;
  static const chat = 3;
  static const settings = 4;
}

/// The five staff destinations, in their fixed order. The labels are the same
/// for every role; each tab's content is what changes with the role.
List<AppDestination> staffDestinations(BuildContext context) => [
  AppDestination(
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
    label: workText(context, 'Home', 'الرئيسية'),
  ),
  AppDestination(
    icon: Icons.calendar_month_outlined,
    selectedIcon: Icons.calendar_month,
    label: workText(context, 'Schedule', 'الجدول'),
  ),
  AppDestination(
    icon: Icons.people_outline,
    selectedIcon: Icons.people,
    label: workText(context, 'Patients', 'المرضى'),
  ),
  AppDestination(
    icon: Icons.forum_outlined,
    selectedIcon: Icons.forum,
    label: workText(context, 'Chat', 'المحادثات'),
  ),
  AppDestination(
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
    label: workText(context, 'Settings', 'الإعدادات'),
  ),
];

/// "Receptionist · Reception" — the signed-in staff member's role and
/// department, or null while the profile loads. The department name comes
/// from the workforce home read every staff Home already makes.
final staffRoleLineProvider = Provider<({String? role, String? department})?>((
  ref,
) {
  final profile = ref.watch(staffProfileProvider).valueOrNull;
  if (profile == null) return null;
  final home = ref.watch(workforceDataProvider('home')).valueOrNull;
  return (role: profile.jobTitle, department: home?['department'] as String?);
});

String staffRoleLabel(BuildContext context, String? jobTitle) =>
    StaffRole.parse(jobTitle) == null
    ? (jobTitle ?? '')
    : wlabel(context, StaffRole.parse(jobTitle)!.name);

String initialsOf(String name) => name
    .split(' ')
    .where((p) => p.isNotEmpty)
    .take(2)
    .map((p) => p[0].toUpperCase())
    .join();

/// A patient chart opened by link (or by Back history) is still role-gated:
/// staff without chart access see why, and a way back to their own Patients
/// tab — the repository refuses the read either way.
class StaffChartGate extends ConsumerWidget {
  const StaffChartGate({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(canProvider(Permission.readPatientChart))) return child;
    return AppScaffold(
      title: workText(context, 'Patients', 'المرضى'),
      children: [
        const SizedBox(height: Space.xl),
        EmptyState(
          icon: Icons.lock_outline,
          message: workText(
            context,
            'Your role does not include clinical chart access. Use the Patients tab for the work your role allows.',
            'لا يتضمن دورك الوصول إلى الملف السريري. استخدم تبويب المرضى للعمل المسموح لدورك.',
          ),
          actionLabel: workText(
            context,
            'Back to Patients',
            'العودة إلى المرضى',
          ),
          onAction: () => context.go(AppRoutes.staffPatients),
        ),
      ],
    );
  }
}
