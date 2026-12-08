library;

import 'package:flutter/material.dart';

import '../../app/theme/theme.dart';
import '../../l10n/app_localizations.dart';

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmLabel,
  String? cancelLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      final t = AppLocalizations.of(context)!;
      final theme = Theme.of(context);
      final destructiveScheme = Radii.cardOf(context) == Radii.card
          ? theme.colorScheme
          : AppColors.patientLight;
      return AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(cancelLabel ?? t.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: destructiveScheme.error,
                    foregroundColor: destructiveScheme.onError,
                  )
                : null,
            child: Text(confirmLabel ?? t.confirm),
          ),
        ],
      );
    },
  );
  return result ?? false;
}
