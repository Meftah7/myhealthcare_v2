library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/di.dart';
import '../features/ai_chat/application/care_navigator.dart';
import '../features/auth/application/session.dart';
import '../features/auth/presentation/splash_overlay.dart';
import 'router.dart';
import 'settings/ui_prefs.dart';

Set<ProviderOrFamily> get deviceScopedProviders => {
  appModeProvider,
  sharedPreferencesProvider,
  appDatabaseProvider,
  passwordHasherProvider,
  authContextProvider,
  accessPolicyProvider,
  recoveryDeliveryProvider,
  aiKeyStoreProvider,
  reminderSchedulerProvider,
  deviceNotifierProvider,
  reminderDispatcherProvider,
  outboxDispatcherProvider,
  seederProvider,
  appBootstrapProvider,
  authRepositoryProvider,
  userRepositoryProvider,
  patientRepositoryProvider,
  departmentRepositoryProvider,
  appointmentRepositoryProvider,
  billingRepositoryProvider,
  paymentGatewayProvider,
  familyLinkRepositoryProvider,
  sickLeaveRepositoryProvider,
  careMessageRepositoryProvider,
  homeVisitRepositoryProvider,
  walkInTicketRepositoryProvider,
  encounterDraftRepositoryProvider,
  encounterRepositoryProvider,
  resultReviewRepositoryProvider,
  exportRepositoryProvider,
  referralRequestRepositoryProvider,
  notificationRepositoryProvider,
  recordRepositoryProvider,
  vitalsRepositoryProvider,
  medicationRepositoryProvider,
  taskRepositoryProvider,
  riskRepositoryProvider,
  aiSummaryRepositoryProvider,
  auditRepositoryProvider,
  settingsRepositoryProvider,
  feedbackRepositoryProvider,
  aiUsageRepositoryProvider,
  careTeamRepositoryProvider,
  staffCredentialRepositoryProvider,
  sessionProvider,
  currentUserProvider,
  routerProvider,
  motionPreferenceProvider,
  themeModeProvider,
  localeProvider,
  textScaleProvider,
  soundsEnabledProvider,
  highContrastProvider,
  hasSeenOnboardingProvider,
  splashRunProvider,
  clinicScheduleProvider,
  settingsSaveFailureProvider,
  adminStatusProvider,
  careNavPlacementProvider,
};

void discardUserScopedState(ProviderContainer container) {
  final keep = deviceScopedProviders;
  final discard = <ProviderBase<Object?>>{};
  for (final element in container.getAllProviderElements()) {
    final provider = element.origin;
    final family = provider.from;
    if (keep.contains(provider) || (family != null && keep.contains(family))) {
      continue;
    }
    discard.add(provider);
  }
  for (final provider in discard) {
    container.invalidate(provider);
  }
}
