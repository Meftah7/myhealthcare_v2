// Admin Home opens Work and Reports; Settings lists each page only once.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/app/router.dart';

import '../support/sessions.dart';

/// Frames plus real time: the database answers on the real event loop.
Future<void> _settle(WidgetTester tester, [int frames = 30]) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets(
    'Work and Reports open from Home and return to it',
    timeout: const Timeout(Duration(minutes: 5)),
    (tester) async {
      final c = (await tester.runAsync(() async {
        final (c, _) = await seededContainer(
          prefs: {'ui.hasSeenOnboarding': true},
        );
        await signInAs(c, 'admin@myhealth.demo');
        return c;
      }))!;
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: c, child: const MyHealthCareApp()),
      );
      await _settle(tester);
      final router = c.read(routerProvider);
      String path() =>
          router.routerDelegate.currentConfiguration.last.matchedLocation;
      Future<void> tap(String label) async {
        await tester.ensureVisible(find.text(label).last);
        await _settle(tester, 3);
        await tester.tap(find.text(label).last);
        await _settle(tester);
        expect(tester.takeException(), isNull, reason: 'after $label');
      }

      Future<void> back() async {
        router.pop();
        await _settle(tester);
      }

      router.go(AppRoutes.adminDashboard);
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: 'Home');
      expect(find.textContaining('overdue'), findsOneWidget);

      // Each number card opens its list.
      for (final (card, route) in [
        ('Total patients', AppRoutes.adminUsers),
        ('Total rooms', '/admin/rooms'),
        ('Consultations', '/admin/reports'),
      ]) {
        await tap(card);
        expect(path(), route, reason: card);
        await back();
        expect(path(), AppRoutes.adminDashboard, reason: card);
      }
      // Quick actions are grouped, without what Home already shows.
      for (final group in ['People', 'Messages', 'Services', 'Records']) {
        expect(find.text(group), findsOneWidget, reason: group);
      }
      for (final repeated in ['Referrals', 'Sick leave', 'All appointments']) {
        expect(find.text(repeated), findsNothing, reason: repeated);
      }

      await tap('Work');
      expect(path(), '/admin/work');
      // Cards name the person, not the record's code.
      expect(find.textContaining(RegExp(r'fbk_|hv_patient')), findsNothing);
      expect(find.textContaining(' · '), findsWidgets);
      await back();
      expect(path(), AppRoutes.adminDashboard);

      await tap('View reports');
      expect(path(), '/admin/reports');
      await tap('Analytics');
      expect(path(), AppRoutes.adminProfileAnalytics);
      await back();
      expect(path(), '/admin/reports');
      await back();
      expect(path(), AppRoutes.adminDashboard);
      expect(find.text('View reports'), findsOneWidget);

      router.go(AppRoutes.adminProfile);
      await _settle(tester);
      for (final kept in [
        'Users',
        'Rooms',
        'Clinic services and schedules',
        'Documents',
        'System configuration',
        'AI activity',
      ]) {
        expect(find.text(kept), findsOneWidget, reason: kept);
      }
      for (final moved in [
        'Work',
        'Reports',
        'Departments',
        'Clinic hours',
        'Document policies',
        'System analytics',
        'Historical demand',
        'AI settings',
        'Audit log',
      ]) {
        expect(find.text(moved), findsNothing, reason: moved);
      }
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      c.dispose();
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
