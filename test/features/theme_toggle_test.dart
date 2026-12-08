import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/app/router.dart';
import 'package:myhealthcare/app/theme/app_colors.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/seed/seeder.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/mfa.dart';
import '../support/test_database.dart';

Future<void> _pump(WidgetTester tester) async {
  for (var i = 0; i < 44; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

void main() {
  testWidgets(
    'department name colour tracks the theme after an in-session toggle, '
    'not just on first launch',
    (tester) async {
      final db = newTestDatabase();
      await Seeder(db).run();
      SharedPreferences.setMockInitialValues({'ui.hasSeenOnboarding': true});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWith((ref) {
            ref.onDispose(db.close);
            return db;
          }),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MyHealthCareApp(),
        ),
      );
      await _pump(tester);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'admin@myhealth.demo',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        Seeder.demoPassword,
      );
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await passMfa(tester);
      await _pump(tester);

      container.read(routerProvider).go(AppRoutes.adminDepartments);
      await _pump(tester);
      await _pump(tester);

      Color? nameColor() =>
          tester.widget<Text>(find.text('Cardiology')).style?.color;

      final initial = nameColor();
      expect(
        initial,
        AppColors.patientLight.onSurface,
        reason: 'first-launch colour should be the light-theme onSurface',
      );

      await tester.tap(find.byTooltip('Switch to dark mode').first);
      await _pump(tester);

      final afterDark = nameColor();
      expect(
        afterDark,
        AppColors.patientDark.onSurface,
        reason:
            'after switching to dark, colour should be the dark-theme '
            'onSurface, not the stale light-theme value',
      );
      expect(afterDark, isNot(initial));

      await tester.tap(find.byTooltip('Switch to light mode').first);
      await _pump(tester);
      final backToLight = nameColor();
      expect(
        backToLight,
        AppColors.patientLight.onSurface,
        reason:
            'switching back to light should restore the exact original '
            'colour, not something else',
      );
    },
  );
}
