library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<void> passMfa(WidgetTester tester) async {
  await _settle(tester);
  if (find.byIcon(Icons.shield_outlined).evaluate().isEmpty) return;
  await tester.tap(find.byType(FilledButton).first);
  await _settle(tester);
}
