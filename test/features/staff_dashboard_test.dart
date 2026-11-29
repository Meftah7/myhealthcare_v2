// A staff member signs in, works the redesigned dashboard: Quick actions,
// a panel scan, the queue, and the task board (P5-04..P5-11 + rebuild).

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

/// Quick actions sit at the end of the lazily built staff Home list.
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

    // Lands on staff Home, laid out like patient Home: one greeting with the
    // role underneath, one primary work card, four figures, today's schedule
    // grouped Ongoing / Upcoming / Completed, then Quick actions.
    expect(find.byType(StaffHomeHeader), findsOneWidget);
    expect(find.byKey(const ValueKey('staff-home-role-line')), findsOneWidget);
    expect(find.byKey(const ValueKey('staff-work-card')), findsOneWidget);
    expect(find.text('On duty'), findsNothing);
    expect(find.text('Visits today'), findsOneWidget);
    expect(find.byKey(const ValueKey('staff-today-schedule')), findsOneWidget);
    await _scrollToQuickAction(tester, 'Quick actions');
    expect(find.text('Quick actions'), findsOneWidget);

    // Run a panel scan from the Quick actions grid.
    expect(find.text('Panel scan'), findsOneWidget);
    await tester.ensureVisible(find.text('Panel scan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Panel scan'));
    // Let the in-memory scan finish and the result snackbar animate in, but
    // stop before its ~4s auto-dismiss.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(find.textContaining('Panel scan complete'), findsOneWidget);

    // Task board is reachable and renders.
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
