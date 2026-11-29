import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/theme.dart';
import 'admin_workspace_shared.dart';

class AdminRequestTabs extends StatelessWidget {
  const AdminRequestTabs({
    required this.sickLeave,
    required this.history,
    required this.onHistoryChanged,
    required this.onQueryChanged,
    super.key,
  });

  final bool sickLeave;
  final bool history;
  final ValueChanged<bool> onHistoryChanged;
  final ValueChanged<String> onQueryChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: Space.xs,
        children: [
          ChoiceChip(
            label: Text(adminText(context, 'Referrals', 'الإحالات')),
            selected: !sickLeave,
            onSelected: (_) => context.go(AppRoutes.adminRequests),
          ),
          ChoiceChip(
            label: Text(adminText(context, 'Sick leave', 'الإجازات المرضية')),
            selected: sickLeave,
            onSelected: (_) => context.go(AppRoutes.adminSickLeaveRequests),
          ),
        ],
      ),
      Wrap(
        spacing: Space.xs,
        children: [
          ChoiceChip(
            label: Text(
              adminText(context, 'Pending review', 'بانتظار المراجعة'),
            ),
            selected: !history,
            onSelected: (_) => onHistoryChanged(false),
          ),
          ChoiceChip(
            label: Text(adminText(context, 'History', 'السجل')),
            selected: history,
            onSelected: (_) => onHistoryChanged(true),
          ),
        ],
      ),
      const SizedBox(height: Space.sm),
      TextField(
        onChanged: onQueryChanged,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          labelText: adminText(
            context,
            'Patient name or CPR',
            'اسم المريض أو الرقم الشخصي',
          ),
        ),
      ),
      const SizedBox(height: Space.md),
    ],
  );
}
