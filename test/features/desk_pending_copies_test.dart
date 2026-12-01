// Reception sees the issued documents waiting for confirmation, each with a
// context menu, and confirming one removes it from the list.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/features/staff_dashboard/presentation/desk_pending_copies.dart';
import 'package:myhealthcare/l10n/app_localizations.dart';

import '../services/document_service_test.dart'
    show TestRenderer, approved, setup, value;
import '../support/sessions.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 80));
  }
}

void main() {
  testWidgets('lists waiting documents with a menu to confirm them', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final (c, id) = (await tester.runAsync(() async {
      final (c, db) = await seededContainer(
        overrides: [
          issuedSickLeaveRendererProvider.overrideWithValue(TestRenderer()),
        ],
      );
      final visit = await setup(db);
      await signInAs(c, 'staff1@myhealth.demo');
      final service = c.read(documentServiceProvider);
      final request = await approved(service, visit);
      final doc = value(
        await service.issue(
          request.id,
          expectedVersion: request.version,
          idempotencyKey: 'desk-list',
        ),
      );
      value(await service.render(doc.id));
      expect(
        (await service.pendingDeskCopies()).isOk,
        isFalse,
        reason: 'only the desk may list them',
      );
      await signInAs(c, 'reception@myhealth.demo');
      return (c, doc.id);
    }))!;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: DeskPendingCopiesSheet()),
        ),
      ),
    );
    await _settle(tester);
    expect(find.byKey(ValueKey('desk-copy-$id')), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('desk-copy-menu-$id')));
    await _settle(tester);
    expect(find.text('Copy reference'), findsOneWidget);
    await tester.tap(find.text('Confirm copy'));
    await _settle(tester);
    // The existing check opens with the document already found.
    expect(find.text('Verify and confirm copy'), findsOneWidget);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.enterText(find.byType(TextField).last, 'Collected at desk');
    await _settle(tester);
    await tester.tap(find.text('Verify and confirm copy'));
    await _settle(tester);
    await tester.tap(find.text('Done'));
    await _settle(tester);
    expect(find.byKey(ValueKey('desk-copy-$id')), findsNothing);
    expect(
      find.text('No documents are waiting for confirmation.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
