library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/settings/ui_prefs.dart';
import '../../../app/theme/theme.dart';
import '../../../core/presentation/app_scaffold.dart';
import '../../../l10n/app_localizations.dart';
import '../application/session.dart';
import 'splash_overlay.dart';

class _OnboardingPage {
  const _OnboardingPage({
    required this.art,
    required this.title,
    required this.body,
  });

  final String art;
  final String title;
  final String body;
}

const double _maxContentWidth = 480;

const double _gutter = Space.xl;

const double _minCard = 120;

const BorderRadius _artRadius = BorderRadius.all(Radius.circular(20));

const BoxFit _artFit = BoxFit.contain;

const ColorFilter _dimArt = ColorFilter.matrix(<double>[
  0.85,
  0,
  0,
  0,
  0,
  0,
  0.85,
  0,
  0,
  0,
  0,
  0,
  0.85,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
]);

TextStyle _headingStyle(BuildContext context) =>
    Theme.of(context).textTheme.headlineSmall!.copyWith(
      fontSize: 24,
      fontWeight: FontWeight.w700,
      height: 1.25,
      color: PatientPalette.of(context).text,
    );

TextStyle _bodyStyle(BuildContext context) =>
    Theme.of(context).textTheme.bodyLarge!.copyWith(
      fontSize: 16,
      height: 1.5,
      color: PatientPalette.of(context).textMuted,
    );

class OnboardingOverlay extends ConsumerStatefulWidget {
  const OnboardingOverlay({super.key});

  @override
  ConsumerState<OnboardingOverlay> createState() => _OnboardingOverlayState();
}

class _OnboardingOverlayState extends ConsumerState<OnboardingOverlay> {
  int _page = 0;
  late final _controller = PageController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    unawaited(ref.read(hasSeenOnboardingProvider.notifier).markSeen());
  }

  void _go(int page) => unawaited(
    _controller.animateToPage(
      page,
      duration: Motion.reduced(context) ? Duration.zero : Motion.medium,
      curve: Motion.standard,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final ready = ref.watch(appReadyProvider);
    final hasSeen = ref.watch(hasSeenOnboardingProvider);
    final signedIn = ref.watch(currentUserProvider) != null;
    if (!ready || hasSeen || signedIn) return const SizedBox.shrink();

    final t = AppLocalizations.of(context)!;
    final pages = [
      _OnboardingPage(
        art: 'assets/images/book-appointment-illustration.png',
        title: t.paOnboardBookTitle,
        body: t.paOnboardBookBody,
      ),
      _OnboardingPage(
        art: 'assets/images/doctor-appointment-legs-uncrossed',
        title: t.paOnboardRecordsTitle,
        body: t.paOnboardRecordsBody,
      ),
      _OnboardingPage(
        art: 'assets/images/explain-report-illustration.png',
        title: t.paOnboardReportsTitle,
        body: t.paOnboardReportsBody,
      ),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppColors.pageGradient(Theme.of(context).brightness),
      ),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    Space.md,
                    Space.xxs,
                    Space.xxs,
                    0,
                  ),
                  child: Row(
                    children: [
                      Expanded(child: AppBrandLockup()),
                      _OnboardingThemeToggle(),
                      _OnboardingLanguageToggle(),
                    ],
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final card = _cardHeight(context, box, pages);
                      return PageView(
                        controller: _controller,
                        onPageChanged: (i) => setState(() => _page = i),
                        children: [
                          for (final page in pages)
                            _OnboardingPageView(page: page, cardHeight: card),
                        ],
                      );
                    },
                  ),
                ),
                _OnboardingNav(
                  page: _page,
                  count: pages.length,
                  onSkip: _finish,
                  onNext: () => _go(_page + 1),
                  onDone: _finish,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static double _cardHeight(
    BuildContext context,
    BoxConstraints box,
    List<_OnboardingPage> pages,
  ) {
    final width = box.maxWidth - 2 * _gutter;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
      )..layout(maxWidth: width);
      final h = painter.height;
      painter.dispose();
      return h;
    }

    final heading = _headingStyle(context);
    final body = _bodyStyle(context);
    var text = 0.0;
    for (final p in pages) {
      text = math.max(
        text,
        measure(p.title, heading) + Space.sm + measure(p.body, body),
      );
    }
    final room = box.maxHeight - Space.xs - _gutter - text - Space.md - 8;
    return math.max(room, _minCard);
  }
}

class _OnboardingThemeToggle extends ConsumerWidget {
  const _OnboardingThemeToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final mode = ref.watch(themeModeProvider);
    final platformIsDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final isDark =
        mode == ThemeMode.dark || (mode == ThemeMode.system && platformIsDark);

    return _IconCircle(
      icon: isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      onTap: () => ref
          .read(themeModeProvider.notifier)
          .set(isDark ? ThemeMode.light : ThemeMode.dark),
      scheme: scheme,
    );
  }
}

class _OnboardingLanguageToggle extends ConsumerWidget {
  const _OnboardingLanguageToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final next = isArabic ? const Locale('en') : const Locale('ar');

    return _IconCircle(
      label: isArabic ? 'EN' : 'ع',
      onTap: () => ref.read(localeProvider.notifier).set(next),
      scheme: scheme,
    );
  }
}

class _IconCircle extends StatelessWidget {
  const _IconCircle({
    required this.onTap,
    required this.scheme,
    this.icon,
    this.label,
  });

  final VoidCallback onTap;
  final ColorScheme scheme;
  final IconData? icon;
  final String? label;

  static const double _diameter = 40;
  static const double _target = 48;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _target,
      height: _target,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Container(
              width: _diameter,
              height: _diameter,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                shape: BoxShape.circle,
                border: Border.all(color: Clay.seam(scheme)),
                boxShadow: Shadows.clay(scheme),
              ),
              child: icon != null
                  ? Icon(icon, size: 19, color: scheme.onSurfaceVariant)
                  : Text(
                      label!,
                      style: TextStyle(
                        fontSize: label == 'EN' ? 13 : 17,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                        height: 1,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingPageView extends StatelessWidget {
  const _OnboardingPageView({required this.page, required this.cardHeight});

  final _OnboardingPage page;
  final double cardHeight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    Widget art = Image.asset(
      page.art,
      key: ValueKey('onboarding-art-${page.art}'),
      fit: _artFit,
      width: double.infinity,
      height: double.infinity,
    );
    if (dark) art = ColorFiltered(colorFilter: _dimArt, child: art);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: _gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Space.xs),
          Container(
            key: ValueKey('onboarding-card-${page.art}'),
            height: cardHeight,
            padding: const EdgeInsets.all(Space.xs),
            decoration: BoxDecoration(
              color: dark
                  ? scheme.surfaceContainerHigh
                  : PatientPalette.of(context).softAccent,
              borderRadius: Radii.cardLarge,
              border: Border.all(color: scheme.outlineVariant),
              boxShadow: Shadows.clay(scheme, raised: true),
            ),
            child: ExcludeSemantics(
              child: ClipRRect(borderRadius: _artRadius, child: art),
            ),
          ),
          const SizedBox(height: _gutter),
          Text(
            page.title,
            textAlign: TextAlign.center,
            style: _headingStyle(context),
          ),
          const SizedBox(height: Space.sm),
          Text(
            page.body,
            textAlign: TextAlign.center,
            style: _bodyStyle(context),
          ),
          const SizedBox(height: Space.md),
        ],
      ),
    );
  }
}

class _OnboardingNav extends StatelessWidget {
  const _OnboardingNav({
    required this.page,
    required this.count,
    required this.onSkip,
    required this.onNext,
    required this.onDone,
  });

  final int page;
  final int count;
  final VoidCallback onSkip;
  final VoidCallback onNext;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final palette = PatientPalette.of(context);
    final last = page == count - 1;
    const target = Size(48, 48);

    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.lg, 0, Space.lg, Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            label: t.onboardingProgress(page + 1, count),
            excludeSemantics: true,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < count; i++)
                  AnimatedContainer(
                    duration: Motion.fast,
                    margin: const EdgeInsets.symmetric(horizontal: Space.xxs),
                    width: i == page ? 20 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == page ? palette.action : scheme.outlineVariant,
                      borderRadius: Radii.pill,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Space.lg),
          OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            spacing: Space.sm,
            overflowSpacing: Space.xs,
            overflowAlignment: OverflowBarAlignment.end,
            children: [
              OutlinedButton(
                key: const ValueKey('onboarding-skip'),
                onPressed: onSkip,
                style: OutlinedButton.styleFrom(
                  minimumSize: target,
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.lg,
                    vertical: Space.sm,
                  ),
                  foregroundColor: palette.action,
                  backgroundColor: scheme.surfaceContainerLowest,
                  side: BorderSide(color: palette.action, width: 1.5),
                  shape: const StadiumBorder(),
                ),
                child: Text(t.onboardingSkip),
              ),
              FilledButton(
                key: ValueKey(
                  last ? 'onboarding-get-started' : 'onboarding-next',
                ),
                onPressed: last ? onDone : onNext,
                style: FilledButton.styleFrom(
                  minimumSize: target,
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.lg,
                    vertical: Space.sm,
                  ),
                  shape: const StadiumBorder(),
                ),
                child: Text(last ? t.onboardingGetStarted : t.nextLabel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
