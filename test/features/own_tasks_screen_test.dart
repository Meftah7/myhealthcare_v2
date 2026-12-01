// The Tasks screen on a phone: add, open, edit and remove an own to-do.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/app/router.dart';
import 'package:myhealthcare/core/di.dart';

import '../support/sessions.dart';

/// Frames plus real time: the database answers on the real event loop.
Future<void> _settle(WidgetTester tester, [int frames = 20]) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await _settle(tester, 3);
  await tester.tap(finder);
  await _settle(tester);
}

Finder _button(String prefix) => find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith(prefix),
);

void main() {
  testWidgets(
    'reception adds, edits and removes a task',
    timeout: const Timeout(Duration(minutes: 5)),
    (tester) async {
      final c = (await tester.runAsync(() async {
        final (c, _) = await seededContainer(
          prefs: {'ui.hasSeenOnboarding': true},
        );
        await c.read(appBootstrapProvider.future);
        await signInAs(c, 'reception@myhealth.demo');
        return c;
      }))!;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: c, child: const MyHealthCareApp()),
      );
      await _settle(tester, 40);
      c.read(routerProvider).go(AppRoutes.staffTasks);
      await _settle(tester, 40);

      expect(find.text('No tasks yet. Press Add task.'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('task-add')));
      await tester.enterText(
        find.byKey(const ValueKey('own-task-title')),
        'Confirm tomorrow bookings',
      );
      await tester.enterText(
        find.byKey(const ValueKey('own-task-note')),
        'Start with the morning',
      );
      await _settle(tester, 10);
      await _tap(tester, find.byKey(const ValueKey('own-task-save')));
      expect(tester.takeException(), isNull);

      Future<void> show(Finder finder) async {
        await tester.scrollUntilVisible(
          finder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await _settle(tester, 3);
      }

      await show(find.text('Confirm tomorrow bookings'));
      await show(find.text('Note: Start with the morning'));
      expect(find.text('Owner: Huda Saleh'), findsOneWidget);

      await show(_button('task-edit-'));
      await _tap(tester, _button('task-edit-'));
      expect(find.text('Start with the morning'), findsWidgets);
      await tester.enterText(
        find.byKey(const ValueKey('own-task-title')),
        'Confirm Sunday bookings',
      );
      await _settle(tester, 10);
      await _tap(tester, find.byKey(const ValueKey('own-task-save')));
      await show(find.text('Confirm Sunday bookings'));
      expect(find.text('Note: Start with the morning'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // The details screen shows the note.
      await show(find.text('Details, source and history').first);
      await _tap(tester, find.text('Details, source and history').first);
      expect(find.text('Note: Start with the morning'), findsWidgets);
      expect(tester.takeException(), isNull);
      c.read(routerProvider).go(AppRoutes.staffTasks);
      await _settle(tester, 30);

      await show(_button('task-remove-'));
      await _tap(tester, _button('task-remove-'));
      await _tap(tester, find.byKey(const ValueKey('own-task-remove-confirm')));
      expect(find.text('Confirm Sunday bookings'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      c.dispose();
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
