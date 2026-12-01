/// The opening screen — the MyHealth mark in a clay tile over a soft glow. It
/// plays a short intro once per launch while the app opens storage and restores
/// the session. If startup is still running when the intro is about to leave,
/// it holds with a progress indicator and fades once the app is ready. A
/// startup that stalls switches to a retry state; a startup that fails steps
/// aside for the router's error screen. Taps pass through it, except on retry.
///
/// Mounted in `MaterialApp.router`'s builder so it covers the first frame and
/// never fights the router.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme.dart';
import '../../../core/di.dart';
import '../../../core/presentation/app_scaffold.dart';
import '../../../l10n/app_localizations.dart';
import '../application/session.dart';

/// Length of the intro, including its closing fade. Tests pump this long to
/// get past the splash.
const kSplashDuration = Duration(milliseconds: 1500);

/// How long startup may run before the splash offers a retry.
const kSplashSlowAfter = Duration(seconds: 8);

/// The point of the intro where the fade-out starts, and where the splash
/// waits if the app is not ready yet.
const _holdAt = 0.85;

/// Whether storage is open and the persisted session has been read — the
/// point at which sign-in or onboarding can be shown.
final appReadyProvider = Provider<bool>((ref) {
  final bootstrap = ref.watch(appBootstrapProvider);
  final restoring = ref.watch(sessionProvider.select((s) => s.isRestoring));
  return bootstrap.hasValue && !bootstrap.isLoading && !restoring;
});

/// How far this launch's intro has played. The root `MaterialApp` is rebuilt
/// from scratch when the signed-in account changes, so this lives outside the
/// widget: a rebuilt splash resumes the intro, and never replays it.
class SplashRun {
  double progress = 0;
  bool done = false;
}

final splashRunProvider = Provider<SplashRun>((ref) => SplashRun());

class SplashOverlay extends ConsumerStatefulWidget {
  const SplashOverlay({super.key});

  @override
  ConsumerState<SplashOverlay> createState() => _SplashOverlayState();
}

class _SplashOverlayState extends ConsumerState<SplashOverlay>
    with SingleTickerProviderStateMixin {
  late final SplashRun _run;
  late final AnimationController _intro;
  Timer? _slowTimer;
  bool _slow = false;

  /// The intro has reached its hold point and startup is still running.
  bool _waiting = false;

  @override
  void initState() {
    super.initState();
    _run = ref.read(splashRunProvider);
    _intro = AnimationController(
      vsync: this,
      duration: kSplashDuration,
      // The reduced-motion version is drawn by this widget (fades only), so
      // the timing itself stays the same.
      animationBehavior: AnimationBehavior.preserve,
      value: _run.progress,
    );
    if (_run.done) return;
    _intro.addListener(_onTick);
    _armSlowTimer();
    unawaited(_intro.forward());
  }

  /// One run from 0 to 1, paused at [_holdAt] only if startup is not finished.
  void _onTick() {
    if (!_waiting && _intro.value >= _holdAt && !ref.read(appReadyProvider)) {
      _waiting = true;
      // Setting the value also stops the animation.
      _intro.value = _holdAt;
      setState(() {});
      return;
    }
    _run.progress = _intro.value;
    if (_intro.value >= 1) {
      _slowTimer?.cancel();
      setState(() => _run.done = true);
    }
  }

  void _resume() {
    if (!mounted || !_waiting) return;
    setState(() => _waiting = false);
    unawaited(_intro.forward());
  }

  void _armSlowTimer() {
    _slowTimer?.cancel();
    _slowTimer = Timer(kSplashSlowAfter, () {
      if (mounted && !ref.read(appReadyProvider)) {
        setState(() => _slow = true);
      }
    });
  }

  void _retry() {
    setState(() => _slow = false);
    ref.invalidate(appBootstrapProvider);
    _armSlowTimer();
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_run.done) return const SizedBox.shrink();

    final ready = ref.watch(appReadyProvider);
    // A failed bootstrap: the router's retry screen beneath says what went
    // wrong, so the splash gets out of its way at once.
    final failed = ref.watch(
      appBootstrapProvider.select((b) => b.hasError && !b.isLoading),
    );
    if (failed) {
      _slowTimer?.cancel();
      _intro.stop();
      _run.done = true;
      return const SizedBox.shrink();
    }
    if (ready) {
      _slowTimer?.cancel();
      _slow = false;
      if (_waiting) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _resume());
      }
    }

    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduced = Motion.reduced(context);

    return IgnorePointer(
      // Only the slow-start retry is interactive.
      ignoring: !_slow,
      child: AnimatedBuilder(
        animation: _intro,
        builder: (context, _) {
          final v = _intro.value;
          double step(
            double from,
            double to, [
            Curve curve = Motion.standard,
          ]) => Interval(from, to, curve: curve).transform(v);
          final swell = math.sin(math.pi * step(0.30, _holdAt, Curves.linear));
          final text = step(0.12, 0.30);

          return Opacity(
            opacity: 1 - step(_holdAt, 1, Curves.easeIn),
            child: ColoredBox(
              color: scheme.surface,
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(Space.lg),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SplashBrandMark(
                            logoOpacity: step(0, 0.16),
                            logoScale: reduced
                                ? 1
                                : 0.88 +
                                      0.12 * step(0, 0.16, Motion.emphasized),
                            glowOpacity: step(0.06, 0.30),
                            glowScale: reduced
                                ? 1
                                : 0.82 + 0.18 * step(0.06, 0.30) + 0.04 * swell,
                            textOpacity: text,
                            textRise: reduced ? 0 : 12 * (1 - text),
                          ),
                          const SizedBox(height: Space.lg),
                          if (_slow) ...[
                            Text(
                              t.splashSlowTitle,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: Space.xs),
                            Text(
                              t.splashSlowBody,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: Space.lg),
                            FilledButton(
                              onPressed: _retry,
                              child: Text(t.tryAgain),
                            ),
                          ] else
                            // The space is kept so the mark does not jump when
                            // the indicator appears.
                            SizedBox.square(
                              dimension: Space.lg,
                              child: _waiting
                                  ? Semantics(
                                      label: t.splashLoadingLabel,
                                      liveRegion: true,
                                      child: const CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                      ),
                                    )
                                  : null,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The MyHealth mark in its brand-gradient tile and soft bloom, with the
/// welcome headline and the spaced wordmark beneath. Shared by the splash
/// overlay and the router's own loading screen so a retried startup looks the
/// same as a cold one. The parameters are the splash intro's current frame;
/// the defaults are the settled mark.
class SplashBrandMark extends StatelessWidget {
  const SplashBrandMark({
    this.logoOpacity = 1,
    this.logoScale = 1,
    this.glowOpacity = 1,
    this.glowScale = 1,
    this.textOpacity = 1,
    this.textRise = 0,
    super.key,
  });

  final double logoOpacity;
  final double logoScale;
  final double glowOpacity;
  final double glowScale;
  final double textOpacity;
  final double textRise;

  static const double _tile = 104;
  static const double _tilePadding = 18;
  static const double _glow = 260;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Shorter than the glow, which bleeds out so the headline sits close.
        SizedBox(
          width: _glow,
          height: _tile + 2 * Space.xl,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: (_tile + 2 * Space.xl - _glow) / 2,
                width: _glow,
                height: _glow,
                child: Opacity(
                  opacity: glowOpacity,
                  child: Transform.scale(
                    scale: glowScale,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppColors.brandGlow,
                      ),
                    ),
                  ),
                ),
              ),
              Opacity(
                opacity: logoOpacity,
                child: Transform.scale(
                  scale: logoScale,
                  child: Container(
                    width: _tile,
                    height: _tile,
                    padding: const EdgeInsets.all(_tilePadding),
                    decoration: BoxDecoration(
                      gradient: AppColors.brandGradient,
                      borderRadius: const BorderRadius.all(Radius.circular(30)),
                      border: Border.all(color: Clay.seam(scheme)),
                      boxShadow: Shadows.glow(AppColors.smartBlue),
                    ),
                    child: const AppLogo(height: _tile - 2 * _tilePadding),
                  ),
                ),
              ),
            ],
          ),
        ),
        Opacity(
          opacity: textOpacity,
          child: Transform.translate(
            offset: Offset(0, textRise),
            child: Column(
              children: [
                Text(
                  AppLocalizations.of(context)!.splashWelcome,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: Space.xs),
                ExcludeSemantics(
                  child: Text(
                    kBrandName,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                      letterSpacing: 4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
