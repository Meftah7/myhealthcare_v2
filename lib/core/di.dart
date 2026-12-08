library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/settings/ui_prefs.dart';
import '../data/db/app_database.dart';
import '../data/repositories/ai_summary_repository_impl.dart';
import '../data/repositories/appointment_repository_impl.dart';
import '../data/repositories/auth_repository_impl.dart';
import '../data/repositories/billing_repository_impl.dart';
import '../data/repositories/care_repository_impl.dart';
import '../data/repositories/consultation_repository_impl.dart';
import '../data/repositories/document_policy_repository_impl.dart';
import '../data/repositories/document_service_impl.dart';
import '../data/repositories/document_verification_repository_impl.dart';
import '../data/repositories/export_repository_impl.dart';
import '../data/repositories/family_link_repository_impl.dart';
import '../data/repositories/identity_repository_impl.dart';
import '../data/repositories/notification_repository_impl.dart';
import '../data/repositories/patient_repository_impl.dart';
import '../data/repositories/record_activity_repository_impl.dart';
import '../data/repositories/record_repository_impl.dart';
import '../data/repositories/result_review_repository_impl.dart';
import '../data/repositories/scoped_grant_repository_impl.dart';
import '../data/repositories/system_repository_impl.dart';
import '../data/repositories/dental_chart_repository_impl.dart';
import '../data/repositories/pharmacy_repository_impl.dart';
import '../data/repositories/task_repository_impl.dart';
import '../data/seed/seeder.dart';
import '../data/sync/outbox.dart';
import '../domain/repositories/document_policy_repository.dart';
import '../domain/repositories/document_service.dart';
import '../domain/repositories/document_verification_repository.dart';
import '../domain/repositories/record_activity_repository.dart';
import '../domain/repositories/dental_chart_repository.dart';
import '../domain/repositories/pharmacy_repository.dart';
import '../domain/repositories/repositories.dart';
import '../domain/repositories/scoped_grant_repository.dart';
import '../services/ai/ai_key_store.dart';
import '../services/auth/access_policy.dart';
import '../services/auth/auth_context.dart';
import '../services/auth/password_hasher.dart';
import '../services/auth/recovery_delivery.dart';
import '../services/notifications/device_notifier.dart';
import '../services/notifications/reminder_dispatcher.dart';
import '../services/notifications/reminder_scheduler.dart';
import '../services/payments/payment_gateway.dart';
import '../services/pdf/issued_sick_leave_pdf.dart';
import 'app_environment.dart';
import 'observability/operational_metrics.dart';

final appModeProvider = Provider<AppMode>((ref) => configuredAppMode);

final operationalMetricsProvider = Provider<OperationalMetrics>((ref) {
  return InMemoryOperationalMetrics();
});

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw StateError(
    'sharedPreferencesProvider must be overridden in ProviderScope',
  );
});

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final passwordHasherProvider = Provider<PasswordHasher>(
  (ref) => const PasswordHasher(),
);

final authContextProvider = Provider<AuthContext>((ref) {
  final context = AuthContext();
  ref.onDispose(context.dispose);
  return context;
});

final accessPolicyProvider = Provider<AccessPolicy>(
  (ref) => AccessPolicy(
    ref.watch(appDatabaseProvider),
    ref.watch(authContextProvider),
  ),
);

final recordActivityRepositoryProvider = Provider<RecordActivityRepository>(
  (ref) => RecordActivityRepositoryImpl(
    ref.watch(appDatabaseProvider),
    ref.watch(accessPolicyProvider),
  ),
);

final scopedGrantRepositoryProvider = Provider<ScopedGrantRepository>(
  (ref) => ScopedGrantRepositoryImpl(
    ref.watch(appDatabaseProvider),
    ref.watch(accessPolicyProvider),
  ),
);

final documentPolicyRepositoryProvider = Provider<DocumentPolicyRepository>(
  (ref) => DocumentPolicyRepositoryImpl(
    ref.watch(appDatabaseProvider),
    ref.watch(accessPolicyProvider),
  ),
);

final issuedSickLeaveRendererProvider = Provider<IssuedSickLeaveRenderer>(
  (ref) => const IssuedSickLeavePdf(),
);

final _localDocumentServiceProvider = Provider<DocumentServiceImpl>(
  (ref) => DocumentServiceImpl(
    ref.watch(appDatabaseProvider),
    ref.watch(accessPolicyProvider),
    ref.watch(documentVerificationRepositoryProvider),
    ref.watch(issuedSickLeaveRendererProvider),
  ),
);

final documentServiceProvider = Provider<DocumentService>(
  (ref) => ref.watch(_localDocumentServiceProvider),
);

final recoveryDeliveryProvider = Provider<RecoveryDelivery>((ref) {
  if (!ref.watch(appModeProvider).isDemo) {
    return const UnavailableRecoveryDelivery();
  }
  final outbox = DemoRecoveryOutbox();
  ref.onDispose(outbox.dispose);
  return outbox;
});

final outboxDispatcherProvider = Provider<OutboxDispatcher>((ref) {
  final metrics = ref.watch(operationalMetricsProvider);
  final dispatcher = OutboxDispatcher(ref.watch(appDatabaseProvider))
    ..autoRetry = true
    ..onFailure = ({required exhausted}) => recordSafely(
      metrics,
      OperationalSignal.deliveryFailed,
      workflow: 'outbox',
      reasonCode: exhausted ? 'exhausted' : 'retrying',
    );
  ref.onDispose(dispatcher.dispose);
  return dispatcher;
});

Future<void> deliverPendingSideEffects(Ref ref) async {
  try {
    await ref.read(outboxDispatcherProvider).drain();
  } on Object {}
}

final aiKeyStoreProvider = Provider<AiKeyStore>((ref) => AiKeyStore());

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => ReminderScheduler(ref.watch(appDatabaseProvider)),
);

final deviceNotifierProvider = Provider<DeviceNotifier>(
  (ref) => platformDeviceNotifier(),
);

final reminderDispatcherProvider = Provider<ReminderDispatcher>((ref) {
  final dispatcher =
      ReminderDispatcher(
          ref.watch(appDatabaseProvider),
          device: ref.watch(deviceNotifierProvider),
        )
        ..autoRetry = true
        ..onDelivered = () => deliverPendingSideEffects(ref);
  ref.onDispose(dispatcher.dispose);
  return dispatcher;
});

Future<void> deliverDueReminders(Ref ref) async {
  try {
    final run = await ref.read(reminderDispatcherProvider).deliverDue();
    final failed = run.failed + run.retrying;
    if (failed > 0) {
      recordSafely(
        ref.read(operationalMetricsProvider),
        OperationalSignal.deliveryFailed,
        workflow: 'reminders',
        count: failed,
      );
    }
  } on Object {}
  await deliverPendingSideEffects(ref);
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepositoryImpl(
    ref.watch(appDatabaseProvider),
    hasher: ref.watch(passwordHasherProvider),
    context: ref.watch(authContextProvider),
    recovery: ref.watch(recoveryDeliveryProvider),
    allowDemoSignIn: ref.watch(appModeProvider).isDemo,
  ),
);

final userRepositoryProvider = Provider<UserRepository>(
  (ref) => UserRepositoryImpl(
    ref.watch(appDatabaseProvider),
    hasher: ref.watch(passwordHasherProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final patientRepositoryProvider = Provider<PatientRepository>(
  (ref) => PatientRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final departmentRepositoryProvider = Provider<DepartmentRepository>(
  (ref) => DepartmentRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final appointmentRepositoryProvider = Provider<AppointmentRepository>(
  (ref) => AppointmentRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final paymentGatewayProvider = Provider<PaymentGateway>(
  (ref) => SimulatedPaymentGateway(ref.watch(appDatabaseProvider)),
);

final billingRepositoryProvider = Provider<BillingRepository>(
  (ref) => BillingRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
    gateway: ref.watch(paymentGatewayProvider),
  ),
);

Future<void> reconcilePendingPayments(Ref ref) async {
  try {
    final resolved = await BillingRepositoryImpl(
      ref.read(appDatabaseProvider),
      gateway: ref.read(paymentGatewayProvider),
    ).reconcilePending();
    if (resolved > 0) {
      recordSafely(
        ref.read(operationalMetricsProvider),
        OperationalSignal.workResolved,
        workflow: 'payment.reconcile',
        count: resolved,
      );
    }
  } on Object {}
}

final familyLinkRepositoryProvider = Provider<FamilyLinkRepository>(
  (ref) => FamilyLinkRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final sickLeaveRepositoryProvider = Provider<SickLeaveRepository>(
  (ref) => SickLeaveRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final careMessageRepositoryProvider = Provider<CareMessageRepository>(
  (ref) => CareMessageRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final homeVisitRepositoryProvider = Provider<HomeVisitRepository>(
  (ref) => HomeVisitRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final walkInTicketRepositoryProvider = Provider<WalkInTicketRepository>(
  (ref) => WalkInTicketRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final encounterDraftRepositoryProvider = Provider<EncounterDraftRepository>(
  (ref) => EncounterDraftRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final encounterRepositoryProvider = Provider<EncounterRepository>(
  (ref) => EncounterRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
    appointments: ref.watch(appointmentRepositoryProvider),
    walkIns: ref.watch(walkInTicketRepositoryProvider),
    documents: ref.watch(_localDocumentServiceProvider),
  ),
);

final documentVerificationRepositoryProvider =
    Provider<DocumentVerificationRepository>(
      (ref) => DocumentVerificationRepositoryImpl(
        ref.watch(appDatabaseProvider),
        access: ref.watch(accessPolicyProvider),
      ),
    );

final exportRepositoryProvider = Provider<ExportRepository>(
  (ref) => ExportRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final resultReviewRepositoryProvider = Provider<ResultReviewRepository>(
  (ref) => ResultReviewRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final referralRequestRepositoryProvider = Provider<ReferralRequestRepository>(
  (ref) => ReferralRequestRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => NotificationRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final recordRepositoryProvider = Provider<RecordRepository>(
  (ref) => RecordRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final vitalsRepositoryProvider = Provider<VitalsRepository>(
  (ref) => VitalsRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final medicationRepositoryProvider = Provider<MedicationRepository>(
  (ref) => MedicationRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final dentalChartRepositoryProvider = Provider<DentalChartRepository>(
  (ref) => DentalChartRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final pharmacyRepositoryProvider = Provider<PharmacyRepository>(
  (ref) => PharmacyRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final taskRepositoryProvider = Provider<TaskRepository>(
  (ref) => TaskRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final riskRepositoryProvider = Provider<RiskRepository>(
  (ref) => RiskRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final aiSummaryRepositoryProvider = Provider<AiSummaryRepository>(
  (ref) => AiSummaryRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final auditRepositoryProvider = Provider<AuditRepository>(
  (ref) => AuditRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final feedbackRepositoryProvider = Provider<FeedbackRepository>(
  (ref) => FeedbackRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final aiUsageRepositoryProvider = Provider<AiUsageRepository>(
  (ref) => AiUsageRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final careTeamRepositoryProvider = Provider<CareTeamRepository>(
  (ref) => CareTeamRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final staffCredentialRepositoryProvider = Provider<StaffCredentialRepository>(
  (ref) => StaffCredentialRepositoryImpl(
    ref.watch(appDatabaseProvider),
    access: ref.watch(accessPolicyProvider),
  ),
);

final seederProvider = Provider<Seeder>(
  (ref) => Seeder(
    ref.watch(appDatabaseProvider),
    seedingEnabled: ref.watch(appModeProvider).isDemo,
  ),
);

final appBootstrapProvider = FutureProvider<void>((ref) async {
  if (ref.read(appModeProvider).isDemo) {
    final seeder = ref.read(seederProvider);
    await seeder.run();
    try {
      await seeder.addDemoActivity();
    } on Object {}
  }
  await ref.read(clinicScheduleProvider.notifier).hydrateFromDatabase();
  await deliverDueReminders(ref);
  await reconcilePendingPayments(ref);
  await sweepNoShows(ref);
});

Future<void> sweepNoShows(Ref ref) async {
  try {
    await ref.read(appointmentRepositoryProvider).markOverdueNoShows();
  } on Object {}
}

final noShowSweepProvider = Provider<void>((ref) {
  final timer = Timer.periodic(
    const Duration(minutes: 1),
    (_) => sweepNoShows(ref),
  );
  ref.onDispose(timer.cancel);
});
