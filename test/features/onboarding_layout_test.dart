// The three onboarding screens at a 320 × 568 phone, in English and Arabic:
// card, text, page dots and buttons all fit without scrolling at the standard
// text size, the heading stays put between pages, the buttons mirror in
// Arabic, and large accessibility text scrolls while the buttons stay on
// screen.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/app/app.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/features/auth/presentation/splash_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fonts.dart';

const _arts = [
  'assets/images/book-appointment-illustration.png',
  'assets/images/doctor-appointment-legs-uncrossed',
  'assets/images/explain-report-illustration.png',
];

const _en = (
  pages: [
    (
      'Book your visit',
      'Choose a clinic or doctor and pick a time that suits you.',
    ),
    (
      'Your records in one place',
      'See your appointments, results and documents.',
    ),
    (
      'Reports made clearer',
      'Attach a MyHealth document and get a simple explanation. Not medical advice.',
    ),
  ],
  skip: 'Skip',
  next: 'Next',
  done: 'Get started',
);

const _ar = (
  pages: [
    ('احجز زيارتك', 'اختر عيادة أو طبيبًا وحدد الوقت الذي يناسبك.'),
    ('سجلاتك في مكان واحد', 'اطّلع على مواعيدك ونتائجك ومستنداتك.'),
    (
      'تقارير أوضح',
      'أرفق مستندًا من ماي هيلث واحصل على شرح بسيط. ليس نصيحة طبية.',
    ),
  ],
  skip: 'تخطَّ',
  next: 'التالي',
  done: 'ابدأ الآن',
);

String _progress(String locale, int page) =>
    locale == 'ar' ? 'الصفحة $page من 3' : 'Page $page of 3';

/// The app's real fonts, so text wraps — and the 320 × 568 fit is measured —
/// as on a phone (the test default font has much wider glyphs).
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

Future<void> _pump(
  WidgetTester tester, {
  required String locale,
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'ui.locale': locale});
  final sp = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        appBootstrapProvider.overrideWith((ref) async {}),
      ],
      child: const MyHealthCareApp(),
    ),
  );
  await tester.pump(kSplashDuration + const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

/// The vertical scroll position of the page currently shown.
ScrollPosition _pageScroll(WidgetTester tester, String title) => tester
    .state<ScrollableState>(
      find
          .ancestor(of: find.text(title), matching: find.byType(Scrollable))
          .first,
    )
    .position;

void _expectFits(
  WidgetTester tester, {
  required String art,
  required String title,
  required String body,
  required String progress,
}) {
  const screen = Rect.fromLTWH(0, 0, 320, 568);
  final card = tester.getRect(find.byKey(ValueKey('onboarding-card-$art')));
  final titleRect = tester.getRect(find.text(title));
  final bodyRect = tester.getRect(find.text(body));
  final navTop = tester.getRect(find.bySemanticsLabel(progress)).top;

  expect(card.height, greaterThanOrEqualTo(120), reason: 'card too small');
  expect(card.bottom, lessThanOrEqualTo(titleRect.top), reason: title);
  expect(bodyRect.bottom, lessThanOrEqualTo(navTop), reason: 'body vs nav');
  expect(screen.contains(card.topLeft), isTrue);
  expect(titleRect.center.dx, moreOrLessEquals(160, epsilon: 1));
  // No scrolling needed at the standard text size.
  expect(_pageScroll(tester, title).maxScrollExtent, 0, reason: title);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  for (final (locale, copy) in const [('en', _en), ('ar', _ar)]) {
    testWidgets('$locale: all pages fit at 320 × 568', (tester) async {
      await _pump(tester, locale: locale);
      final skip = find.byKey(const ValueKey('onboarding-skip'));
      final next = find.byKey(const ValueKey('onboarding-next'));
      final done = find.byKey(const ValueKey('onboarding-get-started'));
      double? headingTop;

      for (final (i, (title, body)) in copy.pages.indexed) {
        final last = i == copy.pages.length - 1;
        final primary = last ? done : next;
        _expectFits(
          tester,
          art: _arts[i],
          title: title,
          body: body,
          progress: _progress(locale, i + 1),
        );
        headingTop ??= tester.getRect(find.text(title)).top;
        expect(tester.getRect(find.text(title)).top, headingTop);
        expect(
          find.descendant(of: skip, matching: find.text(copy.skip)),
          findsOne,
        );
        expect(
          find.descendant(
            of: primary,
            matching: find.text(last ? copy.done : copy.next),
          ),
          findsOne,
        );
        for (final button in [skip, primary]) {
          final r = tester.getRect(button);
          expect(r.bottom, lessThanOrEqualTo(568));
          expect(r.height, greaterThanOrEqualTo(48));
        }
        // Skip at the reading start, the primary button at the end.
        final skipX = tester.getCenter(skip).dx;
        final primaryX = tester.getCenter(primary).dx;
        expect(
          locale == 'ar' ? skipX > primaryX : skipX < primaryX,
          isTrue,
          reason: 'order',
        );

        if (!last) {
          await tester.tap(next);
          await _settle(tester);
        }
      }

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('$locale: large text scrolls, buttons stay reachable', (
      tester,
    ) async {
      await _pump(tester, locale: locale, textScale: 3);
      final next = find.byKey(const ValueKey('onboarding-next'));
      expect(tester.getRect(next).bottom, lessThanOrEqualTo(568));
      expect(
        _pageScroll(tester, copy.pages.first.$1).maxScrollExtent,
        greaterThan(0),
      );
      expect(tester.takeException(), isNull);

      for (var i = 0; i < 2; i++) {
        await tester.tap(next);
        await _settle(tester);
      }
      final done = find.byKey(const ValueKey('onboarding-get-started'));
      expect(tester.getRect(done).bottom, lessThanOrEqualTo(568));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
    });
  }
}
