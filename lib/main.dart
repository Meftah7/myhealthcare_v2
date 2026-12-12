import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/settings/ui_prefs.dart';
import 'app/shared_mode.dart';
import 'core/di.dart';
import 'core/observability/operational_metrics.dart';
import 'data/remote/shared_client.dart';
import 'data/sync/idempotency.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  await showOnboardingAgain(prefs);

  final shared = kSharedApiOrigin.isEmpty
      ? null
      : SharedClient(kSharedApiOrigin, endSessionOnForbidden: false);
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      if (shared != null) ...sharedModeOverrides(shared),
    ],
  );
  if (shared != null) bindSharedSession(container);

  final metrics = container.read(operationalMetricsProvider);
  recordSafely(metrics, OperationalSignal.sessionStarted);
  IdempotencyGuard.onDuplicatePrevented = (scope) => recordSafely(
    metrics,
    OperationalSignal.duplicatePrevented,
    workflow: scope,
  );

  final previousFlutterError = FlutterError.onError;
  FlutterError.onError = (details) {
    recordSafely(
      metrics,
      OperationalSignal.appCrash,
      workflow: 'flutter.framework',
      reasonCode: 'uncaught_error',
    );
    previousFlutterError?.call(details);
  };

  final previousPlatformError = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (error, stack) {
    recordSafely(
      metrics,
      OperationalSignal.appCrash,
      workflow: 'platform.async',
      reasonCode: 'uncaught_error',
    );
    return previousPlatformError?.call(error, stack) ?? false;
  };

  container.read(appBootstrapProvider);
  if (shared == null) container.read(noShowSweepProvider);

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const MyHealthCareApp(),
    ),
  );
}
