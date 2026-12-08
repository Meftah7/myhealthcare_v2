library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/settings/ui_prefs.dart';

class LanguageIconToggle extends ConsumerWidget {
  const LanguageIconToggle({super.key});

  static const double _diameter = 40;
  static const double _target = 48;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final next = isArabic ? const Locale('en') : const Locale('ar');

    return IconButton(
      tooltip: isArabic ? 'Switch to English' : 'Switch to Arabic',
      onPressed: () => ref.read(localeProvider.notifier).set(next),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(
        width: _target,
        height: _target,
      ),
      icon: Container(
        width: _diameter,
        height: _diameter,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          shape: BoxShape.circle,
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Text(
          isArabic ? 'EN' : 'ع',
          style: TextStyle(
            fontSize: isArabic ? 13 : 17,
            fontWeight: FontWeight.w600,
            color: scheme.onSurfaceVariant,
            height: 1,
          ),
        ),
      ),
    );
  }
}
