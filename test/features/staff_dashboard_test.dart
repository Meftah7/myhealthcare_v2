import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/app/router.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/seed/seeder.dart';
import 'package:myhealthcare/features/staff_dashboard/presentation/staff_dashboard_screen.dart';
import 'package:myhealthcare/features/staff_dashboard/presentation/staff_home.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/mfa.dart';
import '../support/test_database.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<void> _scrollToQuickAction(WidgetTester tester, String label) async {
  await tester.scrollUntilVisible(
    find.text(label),
    300,
    scrollable: find.byType(Scrollable).last,
  );
  await _settle(tester);
}

void main() {
  testWidgets('staff dashboard: sign in, quick actions, scan panel, tasks', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = newTestDatabase();
    await Seeder(db).run();

    SharedPreferences.setMockInitialValues({'ui.hasSeenOnboarding': true});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWith((ref) {
            ref.onDispose(db.close);
            return db;
          }),
        ],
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

    expect(find.byType(StaffHomeHeader), findsOneWidget);
    expect(find.byKey(const ValueKey('staff-home-role-line')), findsOneWidget);
    expect(find.byKey(const ValueKey('staff-work-card')), findsOneWidget);
    expect(find.text('On duty'), findsNothing);
    expect(find.text('Visits today'), findsOneWidget);
    expect(find.byKey(const ValueKey('staff-today-schedule')), findsOneWidget);
    await _scrollToQuickAction(tester, 'Quick actions');
    expect(find.text('Quick actions'), findsOneWidget);

    expect(find.text('Panel scan'), findsOneWidget);
    await tester.ensureVisible(find.text('Panel scan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Panel scan'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(find.textContaining('Panel scan complete'), findsOneWidget);

    final scope = ProviderScope.containerOf(
      tester.element(find.byType(StaffDashboardScreen)),
    );
    scope.read(routerProvider).go(AppRoutes.staffTasks);
    await _settle(tester);
    expect(find.text('Task board'), findsOneWidget);

    scope.read(routerProvider).go(AppRoutes.staffChat);
    await _settle(tester);
    expect(find.widgetWithText(AppBar, 'Chat'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
