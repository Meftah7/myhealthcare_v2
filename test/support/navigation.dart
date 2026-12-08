import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/shell/app_shell.dart';
import 'package:myhealthcare/core/ui/patient/patient_bottom_navigation.dart';
import 'package:myhealthcare/core/ui/patient/patient_components.dart';
import 'package:myhealthcare/features/patient/presentation/patient_drawer.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<void> selectCompactDestination(WidgetTester tester, String label) async {
  if (find.byType(PatientBottomNavigation).evaluate().isNotEmpty &&
      find.byType(CompactNavigation).evaluate().isEmpty) {
    await tester.tap(
      find
          .descendant(
            of: find.byType(PatientBottomNavigation),
            matching: find.text(label),
          )
          .first,
    );
  } else if (find.byType(NavigationBar).evaluate().isNotEmpty) {
    final direct = find.widgetWithText(NavigationDestination, label);
    if (direct.evaluate().isNotEmpty) {
      await tester.tap(direct);
    } else {
      await tester.tap(find.widgetWithText(NavigationDestination, 'More'));
      await _settle(tester);
      final destination = find.widgetWithText(ListTile, label).last;
      await tester.ensureVisible(destination);
      await tester.tap(destination);
    }
  } else {
    await tester.tap(
      find
          .descendant(
            of: find.byType(CompactNavigation),
            matching: find.byType(ListTile),
          )
          .first,
    );
    await _settle(tester);
    final destination = find.widgetWithText(ListTile, label).last;
    await tester.ensureVisible(destination);
    await tester.tap(destination);
  }
  await _settle(tester);
}

Future<List<String>> compactNavigationLabels(WidgetTester tester) async {
  final menu = find.byType(CompactNavigation).evaluate().isNotEmpty;
  if (menu) {
    await tester.tap(
      find
          .descendant(
            of: find.byType(CompactNavigation),
            matching: find.byType(ListTile),
          )
          .first,
    );
    await _settle(tester);
  }
  final labels = tester
      .widgetList<Text>(
        find.descendant(
          of: menu
              ? find.byType(BottomSheet)
              : find.byType(PatientBottomNavigation).evaluate().isNotEmpty
              ? find.byType(PatientBottomNavigation)
              : find.byType(NavigationBar),
          matching: find.byType(Text),
        ),
      )
      .map((text) => text.data ?? '')
      .toList();
  if (menu) {
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await _settle(tester);
  }
  return labels;
}

Future<void> openQuickAccess(WidgetTester tester, String id) async {
  final tile = find.byKey(ValueKey('catalog-$id'));
  if (tile.evaluate().isEmpty) {
    final home = find.text('Home');
    if (home.evaluate().isNotEmpty) {
      await tester.tap(home.first);
      await _settle(tester);
    }
  }
  await tester.scrollUntilVisible(
    tile,
    300,
    scrollable: find
        .descendant(
          of: find.byType(PatientPageScaffold),
          matching: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          ),
        )
        .first,
  );
  await _settle(tester);
  await tester.tap(tile);
  await _settle(tester);
}

Future<void> openDrawerItem(WidgetTester tester, String id) async {
  final railAccount = find.byKey(const ValueKey('patient-rail-account'));
  final menu = find.byTooltip('Open navigation menu');
  if (railAccount.evaluate().isNotEmpty || menu.evaluate().isNotEmpty) {
    await tester.tap(
      railAccount.evaluate().isNotEmpty ? railAccount : menu.first,
    );
    await _settle(tester);
  }
  final row = find.byKey(ValueKey('drawer-$id'));
  final sidebar = find.byKey(const ValueKey('app-sidebar'));
  await tester.scrollUntilVisible(
    row,
    120,
    scrollable: find
        .descendant(
          of: sidebar.evaluate().isEmpty ? find.byType(PatientDrawer) : sidebar,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.ensureVisible(row);
  await _settle(tester);
  await tester.tap(row);
  await _settle(tester);
}
