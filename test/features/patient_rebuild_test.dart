// Patient rebuild (approved blue design, updated spec): theme tokens, the
// signed-in route policy, catalogue scope (Future work), the five-tab shell,
// Home section order and the native drawer.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/app/router.dart';
import 'package:myhealthcare/app/theme/theme.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/core/ui/patient/patient_bottom_navigation.dart';
import 'package:myhealthcare/data/seed/seeder.dart';
import 'package:myhealthcare/features/auth/application/session.dart';
import 'package:myhealthcare/features/health_tools/presentation/health_tools_screens.dart';
import 'package:myhealthcare/features/service_catalog/application/home_shortcuts.dart';
import 'package:myhealthcare/features/service_catalog/domain/patient_catalog.dart';
import 'package:myhealthcare/features/service_catalog/presentation/catalog_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/mfa.dart';
import '../support/test_database.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<ProviderContainer> _pumpApp(WidgetTester tester) async {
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
  return container;
}

String _location(ProviderContainer c) =>
    c.read(routerProvider).routerDelegate.currentConfiguration.uri.path;

void main() {
  group('blue patient theme', () {
    test('patient themes use the approved clay tokens', () {
      final light = AppTheme.patientLight;
      Color filled(ThemeData t) =>
          t.filledButtonTheme.style!.backgroundColor!.resolve(<WidgetState>{})!;
      // Smart blue actions on the blue-slate clay page (DESIGN.md §2).
      expect(filled(light), AppColors.smartBlue);
      expect(light.scaffoldBackgroundColor, const Color(0xFFEEF2F7));
      expect(light.colorScheme.onSurface, AppColors.prussianBlue3);
      expect(
        light.extension<PatientPalette>()!.softAccent,
        const Color(0xFFDCEAF8),
      );

      final dark = AppTheme.patientDark;
      expect(dark.scaffoldBackgroundColor, AppColors.prussianBlue3);
      expect(dark.extension<PatientPalette>()!.card, AppColors.prussianBlue);
      // The lightest palette step keeps filled actions AA on navy.
      expect(filled(dark), AppColors.lavenderGrey);
      // Readable light blue-grey for small links/icons on navy.
      expect(dark.extension<PatientPalette>()!.link, const Color(0xFFB9C4D6));
    });

    test('staff/admin themes share the approved patient palette', () {
      expect(AppTheme.light.colorScheme, AppTheme.patientLight.colorScheme);
      expect(AppTheme.dark.colorScheme, AppTheme.patientDark.colorScheme);
      expect(
        AppTheme.light.extension<PatientPalette>(),
        same(PatientPalette.light),
      );
      expect(
        AppTheme.dark.extension<PatientPalette>(),
        same(PatientPalette.dark),
      );
    });
  });

  group('route policy', () {
    test('only internal routes are resumed after sign-in', () {
      expect(isSafeReturnRoute('/patient/timeline/documents'), isTrue);
      expect(isSafeReturnRoute('/patient/appointments/book?dept=d1'), isTrue);
      expect(isSafeReturnRoute('https://evil.example'), isFalse);
      expect(isSafeReturnRoute('//evil.example/x'), isFalse);
      expect(isSafeReturnRoute(AppRoutes.login), isFalse);
      expect(isSafeReturnRoute('/'), isFalse);
    });
  });

  group('catalogue scope', () {
    final all = {
      ...PatientCatalog.quickAccess.values.expand((g) => g),
      ...PatientCatalog.services,
      ...PatientCatalog.quickTools,
      ...PatientCatalog.promotions,
      ...PatientCatalog.drawerTools,
    };

    test('Services omits policy links and removed service tiles', () {
      final ids = PatientCatalog.services.map((item) => item.id);
      for (final id in [
        'terms',
        'privacy',
        'water-tracking',
        'complete-checkup',
        'blood-donation',
        'indoor-navigation',
        'vitals',
      ]) {
        expect(ids, isNot(contains(id)));
      }
    });

    test('Quick Access keeps the daily-care features, records first', () {
      final ids = PatientCatalog.quickAccess.values
          .expand((g) => g)
          .map((i) => i.id)
          .toSet();
      expect(
        ids,
        containsAll([
          'records',
          'medications',
          'documents',
          'explain-report',
          'nutrition',
          'find-doctor',
          'book-appointment',
          'visited-doctors',
          'messages',
          'notifications',
          'home-visits',
        ]),
      );
      expect(
        PatientCatalog.quickAccess[QuickAccessGroup.records]!
            .take(4)
            .map((i) => i.id),
        ['records', 'documents', 'explain-report', 'nutrition'],
      );
      // Wellbeing tools are not on Home: Vitals and the health summary open
      // from Records.
      for (final id in ['vitals', 'summary', 'calculators', 'converters']) {
        expect(ids, isNot(contains(id)));
      }
      // Imaging results are listed in Records and allergies have their own
      // Home alert, so neither needs a Quick Access tile.
      expect(ids, isNot(contains('imaging')));
      expect(ids, isNot(contains('allergies')));
      // Neither Home nor Services offers these two.
      for (final id in ['emergency', 'select-hospital']) {
        expect(all.map((item) => item.id), isNot(contains(id)));
      }
      expect(all.map((item) => item.id), isNot(contains('sick-leave')));
      expect(all.map((item) => item.id), isNot(contains('appointments')));
      expect(PatientCatalog.documents.route, AppRoutes.patientDocuments);
      expect(
        PatientCatalog.bookAppointment.route,
        AppRoutes.patientBookLanding,
      );
      // Account administration moved to the drawer.
      expect(ids, isNot(contains('billing')));
      expect(PatientCatalog.drawerTools.map((i) => i.id), [
        'family',
        'billing',
        'feedback',
      ]);
    });

    test('catalogue items show Future work where applicable', () {
      for (final id in [
        'home-visits',
        'virtual-care',
        'weather',
        'news',
        'wearables',
        'pharmacy',
        'health-trackers',
      ]) {
        expect(
          all.firstWhere((i) => i.id == id).isFutureWork,
          isTrue,
          reason: id,
        );
      }
      // Owner-approved scope (2026-10-13): Messages;
      // (2026-11-29): Nutrition, Family & linked accounts, Billing & payments;
      // (2026-11-30): Notifications, Feedback.
      for (final id in [
        'messages',
        'nutrition',
        'family',
        'billing',
        'notifications',
        'feedback',
        'specialty-guide',
      ]) {
        expect(
          all.firstWhere((i) => i.id == id).isFutureWork,
          isFalse,
          reason: id,
        );
      }
      // Core proposal features are never relabelled — including the report
      // chatbot while its live model is pending.
      for (final id in [
        'records',
        'documents',
        'explain-report',
        'book-appointment',
      ]) {
        expect(
          all.firstWhere((i) => i.id == id).isFutureWork,
          isFalse,
          reason: id,
        );
      }
    });

    test(
      'supplementary features work; planned integrations explain limits',
      () {
        for (final item in all) {
          switch (item.scope) {
            case CatalogScope.supplementary:
              expect(item.isAvailable, isTrue, reason: item.id);
              expect(item.action, isNot(CatalogActionKind.futureWork));
            case CatalogScope.planned:
              expect(item.action, switch (item.id) {
                'select-hospital' => CatalogActionKind.selectHospital,
                'e-referral' || 'wearables' => CatalogActionKind.serviceDetail,
                _ => CatalogActionKind.futureWork,
              }, reason: item.id);
              // Planned items never route to a working feature; a detail
              // page only explains Future work.
              expect(
                item.route,
                item.action == CatalogActionKind.serviceDetail
                    ? AppRoutes.patientServiceDetail(item.id)
                    : isNull,
                reason: item.id,
              );
            case CatalogScope.core:
              if (item.action == CatalogActionKind.route) {
                expect(
                  item.route!.startsWith('/patient/') ||
                      item.route!.startsWith('/policies/'),
                  isTrue,
                  reason: item.id,
                );
              }
          }
        }
        // Weather and News: explanation only, no source or tab.
        expect(PatientCatalog.weather.scope, CatalogScope.planned);
        expect(PatientCatalog.news.scope, CatalogScope.planned);
      },
    );
  });

  group('health tools', () {
    test('validated inputs and standard formulas', () {
      expect(parseInRange('70', 2, 400), 70);
      expect(parseInRange('70,5', 2, 400), 70.5);
      expect(parseInRange('-1', 2, 400), isNull);
      expect(parseInRange('abc', 2, 400), isNull);
      expect(bmi(70, 175), closeTo(22.86, 0.01));
      expect(bodySurfaceArea(70, 175), closeTo(1.84, 0.01));
    });
  });

  testWidgets('signed-in shell: tabs, Home order, drawer and sign-out', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final c = await _pumpApp(tester);

    // Signed out: sign-in is required (no guest Home).
    expect(find.widgetWithText(TextFormField, 'Email'), findsOneWidget);
    c.read(routerProvider).go(AppRoutes.patientHome);
    await _settle(tester);
    expect(_location(c), AppRoutes.login);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'patient3@myhealth.demo',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      Seeder.demoPassword,
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await passMfa(tester);
    await _settle(tester);
    expect(_location(c), AppRoutes.patientHome);

    // The patient bar (or its large-text menu fallback) is in place.
    expect(find.byType(PatientBottomNavigation), findsOneWidget);

    // Quick Access sits directly below the Services carousel.
    final servicesY = tester.getTopLeft(find.text('View All').last).dy;
    final quickY = tester
        .getTopLeft(find.byKey(const ValueKey('quick-access')))
        .dy;
    expect(quickY, greaterThan(servicesY));
    // Supplementary features carry a visible Future work label.
    expect(find.text('Future work'), findsWidgets);

    for (final id in ['book-appointment', 'documents', 'explain-report']) {
      expect(find.byKey(ValueKey('tool-$id')), findsOneWidget);
      expect(find.byKey(ValueKey('catalog-$id')), findsNothing);
    }

    await tester.tap(find.byKey(const ValueKey('shortcuts-edit')));
    await _settle(tester);
    final removeDoctor = find.byKey(
      const ValueKey('shortcut-remove-find-doctor'),
    );
    expect(
      tester
          .widget<IconButton>(removeDoctor)
          .style!
          .backgroundColor!
          .resolve({}),
      Colors.red,
    );
    await tester.tap(removeDoctor);
    await _settle(tester);
    expect(find.byKey(const ValueKey('catalog-find-doctor')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('shortcut-add-find-doctor')),
      findsOneWidget,
    );
    final addMedications = find.byKey(
      const ValueKey('shortcut-add-medications'),
    );
    await tester.ensureVisible(addMedications);
    expect(
      tester
          .widget<IconButton>(addMedications)
          .style!
          .backgroundColor!
          .resolve({}),
      Colors.green,
    );
    final medicationsTile = find.byKey(const ValueKey('catalog-medications'));
    expect(
      tester
          .getRect(medicationsTile)
          .contains(tester.getCenter(addMedications)),
      isTrue,
    );
    await tester.tap(addMedications);
    await _settle(tester);
    expect(medicationsTile, findsNothing);

    c.read(routerProvider).go(AppRoutes.patientServices);
    await _settle(tester);
    expect(find.text('Health Tools'), findsNothing);
    expect(find.text('Future work extensions'), findsNothing);
    final carousel = find.byType(ServiceCarousel);
    expect(tester.widget<ServiceCarousel>(carousel).items, [
      PatientCatalog.bookAppointment,
      PatientCatalog.explainReport,
      PatientCatalog.virtualCare,
      PatientCatalog.homeVisits,
    ]);
    for (final item in PatientCatalog.promotions) {
      expect(find.byKey(ValueKey('catalog-${item.id}')), findsNothing);
    }
    final addNutrition = find.byKey(const ValueKey('shortcut-add-nutrition'));
    await tester.ensureVisible(addNutrition);
    await tester.pump();
    await tester.tap(addNutrition);
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('shortcuts-save')));
    await _settle(tester);

    c.invalidate(homeShortcutsProvider);
    c.read(routerProvider).go(AppRoutes.patientHome);
    await _settle(tester);
    expect(find.byKey(const ValueKey('tool-find-doctor')), findsNothing);
    expect(find.byKey(const ValueKey('tool-medications')), findsOneWidget);
    expect(find.byKey(const ValueKey('tool-nutrition')), findsOneWidget);
    expect(find.byKey(const ValueKey('catalog-nutrition')), findsNothing);
    expect(find.byKey(const ValueKey('catalog-medications')), findsNothing);
    expect(find.byKey(const ValueKey('catalog-find-doctor')), findsOneWidget);
    expect(find.byKey(const ValueKey('shortcuts-edit')), findsOneWidget);

    // Messages is its own branch at its preserved path.
    c.read(routerProvider).go(AppRoutes.patientMessages);
    await _settle(tester);
    expect(_location(c), AppRoutes.patientMessages);
    c.read(routerProvider).go(AppRoutes.patientHome);
    await _settle(tester);

    // The native drawer holds the account actions.
    await tester.tap(find.byTooltip('Open navigation menu').first);
    await _settle(tester);
    expect(find.byType(Drawer), findsOneWidget);
    for (final key in [
      'drawer-profile',
      'drawer-personal',
      'drawer-health',
      'drawer-preferences',
      'drawer-family',
      'drawer-billing',
      'drawer-feedback',
      'drawer-sign-out',
    ]) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    // There is no About & support section in the drawer.
    for (final key in ['drawer-about', 'drawer-terms', 'drawer-privacy']) {
      expect(find.byKey(ValueKey(key)), findsNothing, reason: key);
    }

    // A drawer row closes the drawer, then navigates.
    await tester.tap(find.byKey(const ValueKey('drawer-billing')));
    await _settle(tester);
    expect(find.byType(Drawer), findsNothing);
    expect(_location(c), AppRoutes.patientBilling);

    // Sign-out is confirmed and ends the session.
    c.read(routerProvider).go(AppRoutes.patientHome);
    await _settle(tester);
    await tester.tap(find.byTooltip('Open navigation menu').first);
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('drawer-sign-out')));
    await _settle(tester);
    expect(c.read(sessionProvider).isAuthenticated, isTrue);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out').last);
    await _settle(tester);
    expect(c.read(sessionProvider).isAuthenticated, isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
