// The front desk opens an account for a patient who has none; the patient
// signs in with the temporary password and must replace it.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/domain/repositories/auth_repository.dart';
import 'package:myhealthcare/features/auth/application/session.dart';
import 'package:myhealthcare/features/staff_dashboard/presentation/front_desk.dart';
import 'package:myhealthcare/l10n/app_localizations.dart';

import '../support/sessions.dart';

const _temporary = 'Temp-4821-x';

PatientRegistration _walkIn({String? phone = '+973 3300 1122'}) =>
    PatientRegistration(
      fullName: 'Walk In Patient',
      nationalId: '900112233',
      phone: phone,
      email: 'walk.in@example.test',
      password: _temporary,
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 80));
  }
}

void main() {
  test('desk account: created, then the password must be replaced', () async {
    final (c, db) = await seededContainer();
    final desk = (await db.select(db.staffProfiles).get()).firstWhere(
      (p) => (p.jobTitle ?? '').toLowerCase().contains('reception'),
    );
    final deskUser = await (db.select(
      db.users,
    )..where((u) => u.id.equals(desk.userId))).getSingle();
    await signInAs(c, deskUser.email);
    final auth = c.read(authRepositoryProvider);

    expect(
      (await auth.registerPatient(_walkIn(phone: null))).isOk,
      isFalse,
      reason: 'phone is required at the desk',
    );
    final created = await auth.registerPatient(_walkIn());
    expect(created.isOk, isTrue, reason: '$created');
    expect(c.read(currentUserProvider)?.id, deskUser.id);
    expect(
      (await auth.registerPatient(_walkIn())).isOk,
      isFalse,
      reason: 'the same CPR / email is refused',
    );

    final session = c.read(sessionProvider.notifier);
    await session.logout();
    final signedIn = await session.login(
      email: '900112233',
      password: _temporary,
    );
    expect(signedIn.isOk, isTrue, reason: '$signedIn');
    expect(c.read(sessionProvider).mustChangePassword, isTrue);

    final id = c.read(currentUserProvider)!.id;
    final same = await auth.changePassword(
      userId: id,
      currentPassword: _temporary,
      newPassword: _temporary,
    );
    expect(same.isOk, isFalse);
    final changed = await auth.changePassword(
      userId: id,
      currentPassword: _temporary,
      newPassword: 'my-own-pass-77',
    );
    expect(changed.isOk, isTrue, reason: '$changed');
    session.passwordChanged();
    expect(c.read(sessionProvider).mustChangePassword, isFalse);

    await session.logout();
    await session.login(email: '900112233', password: 'my-own-pass-77');
    expect(c.read(sessionProvider).mustChangePassword, isFalse);
  });

  testWidgets('reception creates an account inside the booking sheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final (c, db) = (await tester.runAsync(seededContainer))!;
    await tester.runAsync(() async {
      final desk = (await db.select(db.staffProfiles).get()).firstWhere(
        (p) => (p.jobTitle ?? '').toLowerCase().contains('reception'),
      );
      final user = await (db.select(
        db.users,
      )..where((u) => u.id.equals(desk.userId))).getSingle();
      await signInAs(c, user.email);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: DeskBookForPatientSheet()),
        ),
      ),
    );
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('desk-new-patient')));
    await _settle(tester);
    for (final (key, value) in [
      ('desk-new-name', 'Walk In Patient'),
      ('desk-new-id', '900112233'),
      ('desk-new-phone', '33001122'),
      ('desk-new-email', 'walk.in@example.test'),
    ]) {
      await tester.enterText(find.byKey(ValueKey(key)), value);
    }
    await tester.tap(find.byKey(const ValueKey('desk-new-create')));
    await _settle(tester);
    expect(
      find.byKey(const ValueKey('desk-temporary-password')),
      findsOneWidget,
    );
    expect(find.text('Walk In Patient'), findsOneWidget);
    expect(find.byKey(const ValueKey('desk-confirm-patient')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
