library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/presentation/appointment_confirmation_overlay.dart';
import '../core/presentation/pointer_input.dart';
import '../domain/enums.dart';
import '../features/auth/application/session.dart';
import '../features/auth/presentation/onboarding_overlay.dart';
import '../features/auth/presentation/session_activity_monitor.dart';
import '../features/auth/presentation/splash_overlay.dart';
import '../features/notifications/presentation/notification_sound_cue.dart';
import '../l10n/app_localizations.dart';
import 'router.dart';
import 'settings/ui_prefs.dart';
import 'theme/theme.dart';

class MyHealthCareApp extends ConsumerWidget {
  const MyHealthCareApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final highContrast = ref.watch(highContrastProvider);
    final user = ref.watch(currentUserProvider);
    final patientLook = user == null || user.role == UserRole.patient;
    return MaterialApp.router(
      key: ValueKey(user?.id),
      title: 'myhealth',
      debugShowCheckedModeBanner: false,
      theme: switch ((patientLook, highContrast)) {
        (true, true) => AppTheme.patientLightHighContrast,
        (true, false) => AppTheme.patientLight,
        (false, true) => AppTheme.lightHighContrast,
        (false, false) => AppTheme.light,
      },
      darkTheme: switch ((patientLook, highContrast)) {
        (true, true) => AppTheme.patientDarkHighContrast,
        (true, false) => AppTheme.patientDark,
        (false, true) => AppTheme.darkHighContrast,
        (false, false) => AppTheme.dark,
      },
      themeMode: ref.watch(themeModeProvider),
      locale: ref.watch(localeProvider),
      supportedLocales: supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => PointerInput(
        child: _AppFrame(
          textScale: ref.watch(textScaleProvider).factor,
          motionPreference: ref.watch(motionPreferenceProvider),
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}

class _AppFrame extends StatelessWidget {
  const _AppFrame({
    required this.textScale,
    required this.motionPreference,
    required this.child,
  });

  final double textScale;
  final MotionPreference motionPreference;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = MediaQuery.textScalerOf(context);
    final scheme = Theme.of(context).colorScheme;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final disableAnimations = switch (motionPreference) {
      MotionPreference.reduced => true,
      MotionPreference.full => false,
      MotionPreference.system => MediaQuery.of(context).disableAnimations,
    };

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: _ScaledTextScaler(base, textScale),
        disableAnimations: disableAnimations,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppColors.pageGradient(
            isLight ? Brightness.light : Brightness.dark,
          ),
        ),
        child: Theme(
          data: Theme.of(
            context,
          ).copyWith(scaffoldBackgroundColor: Colors.transparent),
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: isLight
                  ? Brightness.dark
                  : Brightness.light,
              statusBarBrightness: isLight ? Brightness.light : Brightness.dark,
              systemNavigationBarColor: scheme.surface,
              systemNavigationBarIconBrightness: isLight
                  ? Brightness.dark
                  : Brightness.light,
            ),
            child: NotificationSoundCue(
              child: SessionActivityMonitor(
                child: Stack(
                  children: [
                    child,
                    const AppointmentConfirmationOverlay(),
                    const OnboardingOverlay(),
                    const SplashOverlay(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScaledTextScaler extends TextScaler {
  const _ScaledTextScaler(this._base, this._factor);

  final TextScaler _base;
  final double _factor;

  @override
  double scale(double fontSize) => _base.scale(fontSize) * _factor;

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => _base.textScaleFactor * _factor;

  @override
  bool operator ==(Object other) =>
      other is _ScaledTextScaler &&
      other._base == _base &&
      other._factor == _factor;

  @override
  int get hashCode => Object.hash(_base, _factor);
}
