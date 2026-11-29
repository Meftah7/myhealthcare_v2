// Same-size renders of the real app after sign-in — patient, reception and
// pharmacy — so the bottom bars can be compared directly, plus each staff
// tab, Arabic, the largest text setting and the laptop sidebar. Writes PNGs
// only when CAPTURE_DIR is set; otherwise skipped.
//
//   CAPTURE_DIR=docs/rebuild_screenshots/staff_navigation \
//     flutter test test/visual/staff_navigation_capture_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/app/router.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/features/auth/presentation/splash_overlay.dart';
import 'package:myhealthcare/features/auth/application/session.dart';
import 'package:myhealthcare/features/care/application/care_providers.dart';
import 'package:myhealthcare/features/workforce/workforce_repository.dart';

import '../support/fonts.dart';
import '../support/sessions.dart';

const _captureDefine = String.fromEnvironment('CAPTURE_DIR');
final _dir =
    Platform.environment['CAPTURE_DIR'] ??
    (_captureDefine.isEmpty ? null : _captureDefine);

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> assets) async {
    final loader = FontLoader(name);
    for (final a in assets) {
      loader.addFont(rootBundle.load(a));
    }
    await loader.load();
  }

  await family('Lexend', [
    'assets/fonts/static/Lexend-Medium.ttf',
    'assets/fonts/static/Lexend-SemiBold.ttf',
  ]);
  await family('Inter', [
    'assets/fonts/static/Inter-Regular.ttf',
    'assets/fonts/static/Inter-Medium.ttf',
    'assets/fonts/static/Inter-SemiBold.ttf',
    'assets/fonts/static/Inter-Bold.ttf',
  ]);
  await family('NotoNaskhArabic', ['assets/fonts/NotoNaskhArabic.ttf']);
  await loadMaterialIcons();
}

void main() {
  const phone = Size(390, 844);
  final shots = <(String, String, String, Size, String, String)>[
    // name, account, route, size, locale, text size
    ('1_patient_home', 'patient1', AppRoutes.patientHome, phone, 'en', 'small'),
    (
      'admin_phone_home',
      'admin',
      AppRoutes.adminDashboard,
      phone,
      'en',
      'small',
    ),
    (
      'admin_phone_requests',
      'admin',
      AppRoutes.adminRequests,
      phone,
      'en',
      'small',
    ),
    (
      'admin_phone_appointments',
      'admin',
      AppRoutes.adminAppointments,
      phone,
      'en',
      'small',
    ),
    (
      'admin_phone_payments',
      'admin',
      AppRoutes.adminBilling,
      phone,
      'en',
      'small',
    ),
    (
      'admin_phone_settings',
      'admin',
      AppRoutes.adminProfile,
      phone,
      'en',
      'small',
    ),
    (
      'admin_narrow_ar',
      'admin',
      AppRoutes.adminDashboard,
      const Size(320, 640),
      'ar',
      'medium',
    ),
    (
      '2_reception_home',
      'reception',
      AppRoutes.staffDashboard,
      phone,
      'en',
      'small',
    ),
    (
      '3_pharmacy_home',
      'pharmacy',
      AppRoutes.staffDashboard,
      phone,
      'en',
      'small',
    ),
    ('4_doctor_home', 'staff1', AppRoutes.staffDashboard, phone, 'en', 'small'),
    ('5_nurse_home', 'nurse', AppRoutes.staffDashboard, phone, 'en', 'small'),
    (
      'patient_chat',
      'patient3',
      AppRoutes.patientMessages,
      phone,
      'en',
      'small',
    ),
    (
      'patient_thread_keyboard_inset',
      'patient3',
      'patient-thread',
      phone,
      'en',
      'small',
    ),
    ('staff_chat', 'staff1', AppRoutes.staffChat, phone, 'en', 'small'),
    (
      'staff_patient_thread_keyboard_inset',
      'staff1',
      'staff-thread',
      phone,
      'en',
      'small',
    ),
    (
      'staff_team_thread_keyboard_inset',
      'staff1',
      'team-thread',
      phone,
      'en',
      'small',
    ),
    for (final (tab, route) in [
      ('schedule', AppRoutes.staffSchedule),
      ('patients', AppRoutes.staffPatients),
      ('chat', AppRoutes.staffChat),
      ('settings', AppRoutes.staffProfile),
    ]) ...[
      ('reception_$tab', 'reception', route, phone, 'en', 'small'),
      ('pharmacy_$tab', 'pharmacy', route, phone, 'en', 'small'),
      ('doctor_$tab', 'staff1', route, phone, 'en', 'small'),
    ],
    (
      'reception_home_ar',
      'reception',
      AppRoutes.staffDashboard,
      phone,
      'ar',
      'small',
    ),
    (
      'pharmacy_home_ar',
      'pharmacy',
      AppRoutes.staffDashboard,
      phone,
      'ar',
      'small',
    ),
    (
      'reception_home_large_text',
      'reception',
      AppRoutes.staffDashboard,
      phone,
      'en',
      'medium',
    ),
    (
      'reception_home_small_text',
      'reception',
      AppRoutes.staffDashboard,
      phone,
      'en',
      'xSmall',
    ),
    (
      'reception_tablet',
      'reception',
      AppRoutes.staffDashboard,
      const Size(800, 1000),
      'en',
      'small',
    ),
    (
      'reception_laptop',
      'reception',
      AppRoutes.staffDashboard,
      const Size(1366, 860),
      'en',
      'small',
    ),
    (
      'patient_laptop',
      'patient1',
      AppRoutes.patientHome,
      const Size(1366, 860),
      'en',
      'small',
    ),
    (
      'admin_laptop',
      'admin',
      AppRoutes.adminDashboard,
      const Size(1366, 860),
      'en',
      'small',
    ),
    (
      'pharmacy_laptop',
      'pharmacy',
      AppRoutes.staffDashboard,
      const Size(1366, 860),
      'en',
      'small',
    ),
    (
      'staff_laptop_ar',
      'reception',
      AppRoutes.staffChat,
      const Size(1366, 860),
      'ar',
      'medium',
    ),
    (
      'staff_narrow_phone_ar',
      'pharmacy',
      AppRoutes.staffChat,
      const Size(320, 640),
      'ar',
      'medium',
    ),
  ];

  for (final (name, account, route, size, locale, textScale) in shots) {
    testWidgets(
      name,
      skip: _dir == null,
      timeout: const Timeout(Duration(minutes: 2)),
      (tester) async {
        await tester.runAsync(_loadFonts);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final (c, _) = (await tester.runAsync(
          () => seededContainer(
            prefs: {
              'ui.hasSeenOnboarding': true,
              'ui.locale': locale,
              'ui.textScale': textScale,
              'ui.themeMode': 'light',
            },
          ),
        ))!;
        var destination = route;
        if (name == 'patient_chat' ||
            name == 'staff_chat' ||
            name.contains('thread_keyboard')) {
          destination = (await tester.runAsync(() async {
            await signInAs(c, 'patient3@myhealth.demo');
            final patient = c.read(currentUserProvider)!;
            final doctor = (await c.read(
              messageableDoctorsProvider.future,
            )).first;
            expect(
              (await c
                      .read(messageActionsProvider)
                      .sendAsCurrentUser(
                        counterpartId: doctor.id,
                        body: 'Could we review my follow-up plan?',
                      ))
                  .isOk,
              isTrue,
            );
            await signInAs(
              c,
              'staff${int.parse(doctor.id.substring(6))}@myhealth.demo',
            );
            expect(
              (await c
                      .read(messageActionsProvider)
                      .sendAsCurrentUser(
                        counterpartId: patient.id,
                        body: 'Yes. Please bring your questions to the visit.',
                      ))
                  .isOk,
              isTrue,
            );
            final workforce = c.read(workforceRepositoryProvider);
            final teamId = await workforce.startConversation('staff_reception');
            await workforce.send(
              teamId,
              'Is the follow-up room available?',
              'capture-team-first',
            );
            if (account == 'patient3')
              await signInAs(c, 'patient3@myhealth.demo');
            return switch (route) {
              'patient-thread' => '${AppRoutes.patientMessages}/${doctor.id}',
              'staff-thread' => AppRoutes.staffInboxThread(
                patient.id,
                name: patient.fullName,
              ),
              'team-thread' => AppRoutes.staffTeamThread(teamId),
              _ => route,
            };
          }))!;
        } else {
          await tester.runAsync(() => signInAs(c, '$account@myhealth.demo'));
        }
        await tester.runAsync(() => c.read(appBootstrapProvider.future));
        await tester.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('capture'),
            child: UncontrolledProviderScope(
              container: c,
              child: const MyHealthCareApp(),
            ),
          ),
        );
        for (var i = 0; i < 24; i++) {
          await tester.pump(const Duration(milliseconds: 80));
        }
        c.read(routerProvider).go(destination);
        for (var i = 0; i < 30; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          await tester.pump(const Duration(milliseconds: 80));
        }
        expect(find.byType(SplashBrandMark), findsNothing);
        expect(
          c.read(routerProvider).routeInformationProvider.value.uri.path,
          destination.split('?').first,
        );
        if (name.contains('thread_keyboard')) {
          final composer = find.byType(TextField);
          await tester.showKeyboard(composer);
          tester.view.viewInsets = const FakeViewPadding(bottom: 270);
          addTearDown(tester.view.resetViewInsets);
          await tester.pump(const Duration(milliseconds: 350));
          expect(composer, findsOneWidget);
          expect(
            tester.getBottomLeft(composer).dy,
            lessThanOrEqualTo(size.height - 270),
          );
        }
        expect(tester.takeException(), isNull);
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('capture')),
        );
        late final ui.Image image;
        await tester.runAsync(
          () async => image = await boundary.toImage(pixelRatio: 2),
        );
        final bytes = await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.png),
        );
        File('$_dir/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
        await tester.pumpWidget(const SizedBox());
        c.dispose();
        await tester.pump(const Duration(seconds: 1));
      },
    );
  }
}
