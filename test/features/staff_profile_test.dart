import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/app/settings/ui_prefs.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/seed/seeder.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/mfa.dart';
import '../support/test_database.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 18; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

void main() {
  testWidgets('staff profile: details + theme + language', (tester) async {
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
    await _settle(tester);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'staff1@myhealth.demo',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      Seeder.demoPassword,
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await passMfa(tester);
    await _settle(tester);

    await tester.tap(find.text('Settings').last);
    await _settle(tester);
    expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);

    Future<void> reveal(Finder f, {double delta = 120}) async {
      await tester.scrollUntilVisible(
        f,
        delta,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last,
      );
      await tester.ensureVisible(f);
      await _settle(tester);
    }

    await reveal(find.widgetWithText(ListTile, 'Account'));
    await tester.tap(find.widgetWithText(ListTile, 'Account'));
    await _settle(tester);
    expect(find.text('Specialty'), findsOneWidget);
    expect(find.text('Department'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await _settle(tester);

    final prefsRow = find.widgetWithText(ListTile, 'Preferences');
    await reveal(prefsRow, delta: -120);
    await tester.tap(prefsRow);
    await _settle(tester);

    await reveal(find.text('Dark'));
    await tester.tap(find.text('Dark'));
    await _settle(tester);
    expect(container.read(themeModeProvider), ThemeMode.dark);

    await reveal(find.text('العربية'));
    await tester.tap(find.text('العربية'));
    await _settle(tester);
    expect(container.read(localeProvider), const Locale('ar'));
    await tester.tap(find.byType(BackButton));
    await _settle(tester);
    expect(find.text('الإعدادات'), findsWidgets);
    expect(
      Directionality.of(tester.element(find.text('الإعدادات').first)),
      TextDirection.rtl,
    );
  });
}
