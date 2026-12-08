library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme.dart';
import '../../patient_home/presentation/notifications_button.dart';

class PatientTopActions extends ConsumerWidget {
  const PatientTopActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        NotificationsButton(),
        SizedBox(width: Space.xs),
      ],
    );
  }
}
