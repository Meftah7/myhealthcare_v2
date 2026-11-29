/// App navigation (P0-06) with role-gated redirects (P2-05).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/di.dart';
import '../features/workforce/role_navigation.dart';
import '../features/workforce/duty_screens.dart';
import '../features/workforce/shared_task_screen.dart';
import '../features/workforce/staff_secondary_pages.dart';
import '../features/staff_dashboard/presentation/staff_patients_screen.dart'
    show StaffPatientContextHeader;
import '../features/workforce/team_screens.dart';
import '../core/presentation/app_scaffold.dart';
import '../core/ui/patient/patient_bottom_navigation.dart';
import '../domain/enums.dart';
import '../features/admin/presentation/admin_ai_log_screen.dart';
import '../features/admin/presentation/admin_appointments_screen.dart';
import '../features/admin/presentation/admin_payments_screen.dart';
import '../features/admin/presentation/admin_billing_screen.dart';
import '../features/admin/presentation/admin_clinic_documents.dart';
import '../features/admin/presentation/admin_finance_report.dart';
import '../features/admin/presentation/admin_forecast_screen.dart';
import '../features/admin/presentation/admin_people_profile.dart';
import '../features/admin/presentation/admin_profile_pages.dart';
import '../features/admin/presentation/admin_profile_screen.dart';
import '../features/admin/presentation/admin_referral_requests_screen.dart';
import '../features/admin/presentation/admin_sick_leave_requests_screen.dart';
import '../features/admin/presentation/admin_top_actions.dart';
import '../features/admin/presentation/admin_work_queue_screen.dart';
import '../features/admin/presentation/admin_workspace_screens.dart';
import '../features/admin/presentation/ai_settings_screen.dart';
import '../features/admin/presentation/audit_log_screen.dart';
import '../features/admin/presentation/clinic_hours_screen.dart';
import '../features/admin/presentation/departments_screen.dart';
import '../features/admin/presentation/document_access_screen.dart';
import '../features/admin/presentation/document_policies_screen.dart';
import '../features/admin/presentation/system_analytics_screen.dart';
import '../features/admin/presentation/user_management_screen.dart';
import '../features/ai_chat/presentation/care_navigator_overlay.dart';
import '../features/ai_chat/presentation/faq_screen.dart';
import '../features/ai_scribe/presentation/clinical_scribe_screen.dart';
import '../features/ai_summary/presentation/ai_summary_screen.dart';
import '../features/appointments/presentation/appointment_detail_screen.dart';
import '../features/appointments/presentation/appointments_screen.dart';
import '../features/auth/application/session.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/auth/presentation/splash_overlay.dart';
import '../features/billing/presentation/payments_screen.dart';
import '../features/booking/presentation/book_appointment_landing.dart';
import '../features/booking/presentation/booking_screen.dart';
import '../features/care/presentation/admin_home_visits_screen.dart';
import '../features/care/presentation/document_workspace_screen.dart';
import '../features/care/presentation/home_visit_screen.dart';
import '../features/care/presentation/issued_documents_screen.dart';
import '../features/care/presentation/messages_screen.dart';
import '../features/consultation/presentation/consultation_screen.dart';
import '../features/health_tools/domain/lab_conversion.dart';
import '../features/health_tools/presentation/emergency_services_screen.dart';
import '../features/health_tools/presentation/estimate_screens.dart';
import '../features/health_tools/presentation/health_tools_directory.dart';
import '../features/health_tools/presentation/health_tools_screens.dart';
import '../features/health_tools/presentation/lab_converter_screen.dart';
import '../features/notifications/presentation/notifications_screen.dart';
import '../features/nutrition/presentation/nutrition_screen.dart';
import '../features/patient/application/profile_screen.dart';
import '../features/patient/presentation/allergies_screen.dart';
import '../features/patient/presentation/linked_account_screen.dart';
import '../features/patient/presentation/patient_drawer.dart';
import '../features/patient/presentation/profile_section_pages.dart';
import '../features/patient/presentation/visited_doctors_screen.dart';
import '../features/patient_chart/presentation/dental_chart_screen.dart';
import '../features/patient_chart/presentation/patient_chart_screen.dart';
import '../features/patient_chart/presentation/patient_summary_screen.dart';
import '../features/patient_home/presentation/patient_home_screen.dart';
import '../features/policies/application/policy_content.dart';
import '../features/policies/presentation/policy_screen.dart';
import '../features/records/presentation/radiology_screen.dart';
import '../features/records/presentation/record_detail_screen.dart';
import '../features/service_catalog/presentation/service_detail_screen.dart';
import '../features/service_catalog/presentation/services_screen.dart';
import '../features/staff_dashboard/presentation/panel_analytics_screen.dart';
import '../features/staff_dashboard/presentation/schedule_work_screen.dart';
import '../features/staff_dashboard/presentation/staff_activity_screen.dart';
import '../features/staff_dashboard/presentation/staff_dashboard_screen.dart';
import '../features/staff_dashboard/presentation/staff_directory_screen.dart';
import '../features/staff_dashboard/presentation/staff_navigation.dart';
import '../features/staff_dashboard/presentation/staff_profile_pages.dart';
import '../features/staff_dashboard/presentation/staff_profile_screen.dart';
import '../features/staff_dashboard/presentation/staff_top_actions.dart';
import '../features/tasks/presentation/task_board_screen.dart';
import '../features/tasks/presentation/task_detail_screen.dart';
import '../features/timeline/presentation/health_records_screen.dart';
import '../features/vitals/presentation/vitals_screen.dart';
import '../l10n/app_localizations.dart';
import 'shared_mode.dart';
import '../features/workspace/workspace_widgets.dart';
import '../features/workspace/workspace_admin_screens.dart';
import 'shell/app_shell.dart';

/// The app's [GoRouter], rebuilt-aware of the session and the one-time
/// bootstrap (dataset seed / migration).
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.onDispose(refresh.dispose);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.listen(appBootstrapProvider, (_, _) => refresh.value++);
  return buildAppRouter(ref, refresh);
});

/// Where a signed-in user of [role] belongs.
String homeForRole(UserRole role) => switch (role) {
  UserRole.patient => AppRoutes.patientHome,
  UserRole.staff => AppRoutes.staffDashboard,
  UserRole.admin => AppRoutes.adminDashboard,
};

bool _canAccess(String location, UserRole role) {
  final area = switch (role) {
    UserRole.patient => '/patient',
    UserRole.staff => '/staff',
    UserRole.admin => '/admin',
  };
  return location == '/' ||
      location == sharedUnavailableRoute ||
      location.startsWith(area) ||
      isPublicInfoRoute(location);
}

/// Whether [role] may open [location] — the router's own area rule, for
/// in-app buttons that must not offer a screen the guard would refuse.
bool canAccessLocation(String location, UserRole role) =>
    _canAccess(Uri.parse(location).path, role);

/// Pages anyone may read, signed in or not (no patient data).
bool isPublicInfoRoute(String location) =>
    location == AppRoutes.policyTerms || location == AppRoutes.policyPrivacy;

/// Every route path in the app, in one place.
abstract final class AppRoutes {
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';

  // Patient
  static const patientHome = '/patient/home';
  static const patientTimeline = '/patient/timeline';
  static const patientVitals = '/patient/home/vitals';
  static const patientBilling = '/patient/home/billing';
  static const patientNotifications = '/patient/home/notifications';
  static const patientAppointments = '/patient/appointments';
  static const patientBook = '/patient/appointments/book';

  /// Appointment detail — pass the appointment id.
  static String patientAppointmentDetail(String id) =>
      '$patientAppointmentHistory/detail/$id';
  static const patientSummary = '/patient/summary';
  static const patientSettings = '/patient/settings';
  static const patientProfilePersonal = '/patient/settings/personal';
  static const patientProfileHealth = '/patient/settings/health';
  static const patientProfilePreferences = '/patient/settings/preferences';
  static const patientProfileFamily = '/patient/settings/family';

  /// A linked family account, viewed through the access its owner granted.
  static String linkedAccount(String ownerPatientId) =>
      '$patientProfileFamily/linked/$ownerPatientId';

  /// Opens Health Records with the Medications view selected (keeps the shell
  /// nav rail / bar visible, unlike a standalone route).
  static const patientMedications = '/patient/timeline?view=medications';
  static const patientNutrition = '/patient/nutrition';
  static const patientImaging = '/patient/timeline/imaging';
  static const patientAllergies = '/patient/timeline/allergies';
  static const patientSickLeave = '/patient/timeline/sick-leave';
  static const patientDocuments = '/patient/timeline/documents';
  static const patientVisitedDoctors = '/patient/appointments/doctors';
  static const patientMessages = '/patient/home/messages';
  static const patientHomeVisit = '/patient/home/home-visit';

  // Patient rebuild — Services tab, tools and booking discovery.
  static const patientServices = '/patient/services';
  static String patientServiceDetail(String id) =>
      '$patientServices/detail/$id';

  /// Public policy documents (readable signed out and by every role).
  static const policyTerms = '/policies/terms';
  static const policyPrivacy = '/policies/privacy';
  static const patientCalculators = '/patient/home/calculators';
  static const patientConverters = '/patient/home/converters';
  static const patientBodyMeasurements = '$patientCalculators/bmi';
  static const patientIdealWeight = '$patientCalculators/ideal-weight';
  static const patientBodyFat = '$patientCalculators/body-fat';
  static const patientDueDate = '$patientCalculators/due-date';
  static const patientOvulation = '$patientCalculators/ovulation';
  static const patientGeneralConverters = '$patientConverters/general';
  static const patientEmergency = '/patient/home/emergency';

  /// Frequently asked questions (opened from the assistant).
  static const patientFaq = '/patient/home/faq';

  /// Full-screen booking discovery; `?mode=virtual` opens the Virtual Care
  /// (future work) explanation. Every path converges on [patientBook].
  static const patientBookLanding = '/patient/book';
  static const patientAppointmentHistory = '$patientBookLanding/history';
  static const patientFindClinic = '/patient/book/clinic';
  static const patientFindDoctor = '/patient/book/doctor';
  static const patientFindRegion = '/patient/book/region';
  static const patientSpecialtyGuide = '/patient/book/specialties';

  /// Record detail — pass the record id: `'$patientTimeline/record/$id'`.
  static String patientRecord(String id) => '$patientTimeline/record/$id';

  // Staff
  static const staffDashboard = '/staff/dashboard';
  static const staffPatients = '/staff/patients';
  static const staffTasks = '/staff/tasks';
  static const staffChat = '/staff/chat';
  static const staffSchedule = '/staff/schedule';
  static const staffScribe = '/staff/scribe';

  /// The consultation page for one appointment — full-screen over the shell.
  static String staffConsultation(String appointmentId) =>
      '/staff/consultation/$appointmentId';

  /// The patient's chart opened from a consultation — full-screen over it,
  /// so Back returns to the visit.
  static String staffConsultationChart(
    String appointmentId,
    String patientId,
  ) => '${staffConsultation(appointmentId)}/chart/$patientId';
  static const staffNotifications = '/staff/dashboard/notifications';
  static const staffProfile = '/staff/profile';
  static const staffInbox = '/staff/dashboard/inbox';

  /// Colleague directory and one staff-to-staff thread — under Chat, so the
  /// Chat tab stays highlighted and Back returns to the conversation list.
  static const staffTeamDirectory = '/staff/chat/colleagues';
  static String staffTeamThread(String id) => '/staff/chat/team/$id';

  /// One patient thread, owned by the Chat tab wherever it is opened from.
  /// [ownerId] opens a colleague's thread this clinician covers.
  static String staffInboxThread(
    String patientId, {
    String? name,
    String? ownerId,
  }) {
    final query = {'name': ?name, 'owner': ?ownerId};
    final base = '$staffChat/$patientId';
    return query.isEmpty
        ? base
        : Uri(path: base, queryParameters: query).toString();
  }

  // Profile-section pages — each its own page, reached from the Profile hub
  // with a back button (mirrors the patient Profile).
  static const staffProfileAccount = '/staff/profile/account';
  static const staffProfileActivity = '/staff/profile/activity';
  static const staffProfileDirectory = '/staff/profile/directory';
  static const staffProfileAnalytics = '/staff/profile/analytics';
  static const staffProfilePreferences = '/staff/profile/preferences';

  static String staffPatientChart(String id) => '$staffPatients/$id';
  static String staffPatientSummary(String id) => '$staffPatients/$id/summary';

  // Admin — nav tabs
  static const adminDashboard = '/admin/dashboard';
  static const adminUsers = '/admin/users';
  static const adminDepartments = '/admin/departments';
  static const adminBilling = '/admin/billing';
  static const adminProfile = '/admin/profile';

  // Admin — operational pushes from the dashboard Quick actions
  static const adminAppointments = '/admin/appointments';
  static const adminRequests = '/admin/requests';
  static const adminFeedback = '/admin/feedback';
  static const adminHomeVisits = '/admin/dashboard/home-visits';
  static const adminReferralRequests = adminRequests;
  static const adminSickLeaveRequests = '$adminRequests?type=sick-leave';

  /// Unowned / overdue clinical work and delivery problems (Phase 6).
  static const adminWorkQueue = '/admin/dashboard/work';
  static const adminNotifications = '/admin/dashboard/notifications';

  // Admin — Profile-section pages, each its own page under the Profile hub
  static const adminProfileAccount = '/admin/profile/account';
  static const adminProfileAudit = '/admin/profile/audit';
  static const adminProfileAnalytics = '/admin/profile/analytics';
  static const adminProfileForecast = '/admin/profile/forecast';
  static const adminProfileAiSettings = '/admin/profile/ai';
  static const adminProfileAiLog = '/admin/profile/ai-log';
  static const adminProfilePreferences = '/admin/profile/preferences';
  static const adminProfileClinicHours = '/admin/profile/clinic-hours';
  static const adminDocumentPolicies = '/admin/profile/document-policies';

  // Deprecated aliases — kept so old deep links / the audit `entityId`
  // strings still resolve. Prefer the `adminProfile*` names.
  static const adminAnalytics = adminProfileAnalytics;
  static const adminAudit = adminProfileAudit;
  static const adminAiSettings = adminProfileAiSettings;
  static const adminAiLog = adminProfileAiLog;
  static const adminForecast = adminProfileForecast;
}

final _rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter buildAppRouter(Ref ref, Listenable refresh) {
  final launch = _LaunchState();
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/',
    debugLogDiagnostics: true,
    refreshListenable: refresh,
    redirect: (context, state) => _guard(ref, state, launch),
    routes: [
      GoRoute(path: '/', builder: (_, _) => const _SplashScreen()),
      GoRoute(
        path: sharedUnavailableRoute,
        builder: (_, state) => SharedModeUnavailableScreen(
          from: state.uri.queryParameters['from'],
        ),
      ),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: AppRoutes.register,
        builder: (_, _) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      // The booking wizard is a focused full-screen flow over the shell — no
      // bottom nav while a multi-step task is in progress (DESIGN.md §6).
      GoRoute(
        path: AppRoutes.patientSummary,
        builder: (_, _) => const _ReturnHome(child: AiSummaryScreen()),
      ),
      GoRoute(
        path: AppRoutes.patientBook,
        // Resumed after a guest sign-in the wizard is the root of the stack,
        // so its back arrow falls back to the Appointments tab.
        builder: (_, state) => _ReturnHome(
          to: AppRoutes.patientBookLanding,
          child: BookingScreen(
            mode: (state.extra as BookingMode?) ?? BookingMode.schedule,
            initialStaffId: state.uri.queryParameters['staff'],
            initialDepartmentId: state.uri.queryParameters['dept'],
            targetPatientId: state.uri.queryParameters['for'],
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.patientAppointments,
        redirect: (_, state) => state.uri.path == AppRoutes.patientAppointments
            ? state.uri.replace(path: AppRoutes.patientBookLanding).toString()
            : null,
        routes: [
          GoRoute(
            path: 'doctors',
            builder: (_, _) => const VisitedDoctorsScreen(),
          ),
          GoRoute(
            path: 'detail/:id',
            redirect: (_, state) => state.uri
                .replace(
                  path: AppRoutes.patientAppointmentDetail(
                    state.pathParameters['id']!,
                  ),
                )
                .toString(),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.policyTerms,
        builder: (_, _) => const PolicyScreen(kind: PolicyKind.terms),
      ),
      GoRoute(
        path: AppRoutes.policyPrivacy,
        builder: (_, _) => const PolicyScreen(kind: PolicyKind.privacy),
      ),
      GoRoute(
        path: AppRoutes.staffScribe,
        builder: (_, state) => ClinicalScribeScreen(
          patientId: state.uri.queryParameters['patient'] ?? '',
        ),
      ),
      GoRoute(
        path: '/staff/consultation/:appointmentId',
        builder: (_, state) => ConsultationScreen(
          appointmentId: state.pathParameters['appointmentId']!,
        ),
        routes: [
          GoRoute(
            path: 'chart/:id',
            builder: (_, state) => PatientChartScreen(
              patientId: state.pathParameters['id']!,
              routeBase: AppRoutes.staffConsultationChart(
                state.pathParameters['appointmentId']!,
                state.pathParameters['id']!,
              ),
            ),
            routes: _chartPages(),
          ),
        ],
      ),
      // Operational pushes from the dashboard Quick actions — full-screen over
      // the shell, with the admin top bar.
      GoRoute(
        path: AppRoutes.adminFeedback,
        builder: (_, _) => const WorkspaceFeedbackScreen(),
      ),

      // Team chat moved under the Chat tab; old links keep working.
      GoRoute(
        path: '/staff/team',
        redirect: (_, _) => AppRoutes.staffTeamDirectory,
      ),
      GoRoute(
        path: '/staff/team-chat/:threadId',
        redirect: (_, state) =>
            AppRoutes.staffTeamThread(state.pathParameters['threadId']!),
      ),

      _patientShell(),
      _staffShell(),
      _adminShell(),
    ],
  );
}

/// Only internal app paths may be resumed after sign-in — never an external
/// URL, a protocol-relative link or another auth screen.
bool isSafeReturnRoute(String route) {
  if (!route.startsWith('/') || route.startsWith('//')) return false;
  final uri = Uri.tryParse(route);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return false;
  const auth = {
    AppRoutes.login,
    AppRoutes.register,
    AppRoutes.forgotPassword,
    '/',
  };
  return !auth.contains(uri.path);
}

/// Whether any account has been signed in since this router was built. A
/// signed-out deep link may only carry its destination through sign-in
/// before that — afterwards a sign-out must never let a different account
/// land on the previous user's location.
class _LaunchState {
  bool sawSignedInUser = false;
}

/// Role-gated routing guard (P2-05).
String? _guard(Ref ref, GoRouterState state, _LaunchState launch) {
  final session = ref.read(sessionProvider);
  final loc = state.matchedLocation;
  const onSplash = '/';
  const publicAuth = {
    AppRoutes.login,
    AppRoutes.register,
    AppRoutes.forgotPassword,
  };
  final onAuthScreen = publicAuth.contains(loc);

  // Dataset still seeding/migrating (or failed to), or the persisted session
  // still loading → sit on the splash so nothing reads half-populated data.
  // A failed seed must hold here too: falling through to the login screen
  // with zero accounts actually created would make every login — including
  // every demo account — fail with "account not found" and no explanation.
  final bootstrap = ref.read(appBootstrapProvider);
  final booting = bootstrap.isLoading || bootstrap.hasError;
  if (booting || session.isRestoring) {
    if (loc == onSplash) return null;
    // A deep link opened at launch (e.g. from the MyHealth website) waits on
    // the splash as `from`, so start-up does not drop the destination.
    final link = state.uri.toString();
    return !launch.sawSignedInUser && isSafeReturnRoute(link)
        ? Uri(path: onSplash, queryParameters: {'from': link}).toString()
        : onSplash;
  }

  // The destination of a launch deep link: the location itself, or the one
  // held on the splash while the app started.
  final pending = loc == onSplash
      ? state.uri.queryParameters['from']
      : state.uri.toString();

  final user = session.user;
  if (user == null) {
    // Every patient, staff and admin area requires sign-in (guest browsing
    // is future work). A protected deep link opened before anyone has signed
    // in this launch carries its (allowlisted) destination through sign-in.
    if (onAuthScreen || isPublicInfoRoute(loc)) return null;
    if (!launch.sawSignedInUser &&
        !session.endedByInactivity &&
        pending != null &&
        isSafeReturnRoute(pending)) {
      return Uri(
        path: AppRoutes.login,
        queryParameters: {'from': pending},
      ).toString();
    }
    return AppRoutes.login;
  }
  launch.sawSignedInUser = true;

  // Signed in: keep them out of the splash / auth screens, and out of
  // another role's area. A sign-in started from a gated destination resumes
  // there (allowlisted internal routes only). The same account signing back
  // in after an idle timeout returns to where it was (the session only
  // carries that location for the account that timed out).
  if (loc == onSplash || onAuthScreen) {
    // From sign-in, or a launch deep link held on the splash while a saved
    // session was restored.
    final from = state.uri.queryParameters['from'];
    if (from != null &&
        isSafeReturnRoute(from) &&
        _canAccess(Uri.parse(from).path, user.role)) {
      return from;
    }
    final resume = session.resumeLocation;
    if (resume != null &&
        session.resumeAccountId == user.id &&
        _canAccess(Uri.parse(resume).path, user.role)) {
      return resume;
    }
    return homeForRole(user.role);
  }
  if (!_canAccess(loc, user.role)) return homeForRole(user.role);
  // Shared-server mode: a screen that reads the device database has no
  // server data to show; explain instead of showing empty local data.
  if (ref.read(sharedModeProvider) && sharedModeBlocks(loc)) {
    return Uri(
      path: sharedUnavailableRoute,
      queryParameters: {'from': loc},
    ).toString();
  }
  return null;
}

class _SplashScreen extends ConsumerWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bootstrap = ref.watch(appBootstrapProvider);
    if (!bootstrap.hasError) {
      return const Scaffold(
        body: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SplashBrandMark(),
                SizedBox(height: 24),
                CircularProgressIndicator(),
              ],
            ),
          ),
        ),
      );
    }
    // Seeding/migration failed (e.g. the browser's local storage refused to
    // open) — say so and let the user retry, instead of silently continuing
    // to a login screen backed by an empty database.
    final t = AppLocalizations.of(context)!;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 40,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                t.startupFailedTitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                t.startupFailedSubtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => ref.invalidate(appBootstrapProvider),
                child: Text(t.tryAgain),
              ),
              const SizedBox(height: 12),
              // Collapsed by default (this is patient-facing), but the raw
              // exception is what actually lets a bug report be fixed —
              // "something went wrong" alone taught us nothing last time.
              if (kDebugMode)
                ExpansionTile(
                  title: Text(
                    t.technicalDetailsLabel,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(bottom: 8),
                  children: [
                    SelectableText(
                      '${bootstrap.error}',
                      textAlign: TextAlign.start,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Patient
// ---------------------------------------------------------------------------

StatefulShellRoute _patientShell() {
  return StatefulShellRoute.indexedStack(
    // Bottom nav order: Home | Records | Appointment | Messages | Services.
    // Messages keeps its old /patient/home/messages paths in its own branch.
    // Branches 5–6 (Nutrition, Profile) are no longer tabs but keep their
    // routes, deep links and stacks; they are reached from Home Quick Access
    // or the drawer, highlight Home and show a back arrow to Home.
    builder: (context, state, navigationShell) {
      final t = AppLocalizations.of(context)!;
      final destinations = [
        AppDestination(
          icon: Icons.home_outlined,
          selectedIcon: Icons.home_rounded,
          label: t.navHome,
        ),
        AppDestination(
          icon: Icons.folder_shared_outlined,
          selectedIcon: Icons.folder_shared,
          label: t.navRecords,
        ),
        AppDestination(
          icon: Icons.calendar_month_outlined,
          selectedIcon: Icons.calendar_month,
          label: t.navAppointments,
        ),
        AppDestination(
          icon: Icons.forum_outlined,
          selectedIcon: Icons.forum,
          label: t.messagesTitle,
        ),
        AppDestination(
          icon: Icons.grid_view_outlined,
          selectedIcon: Icons.grid_view_rounded,
          label: t.paServices,
        ),
      ];
      return AppShell(
        navigationShell: navigationShell,
        // Not on Messages: it would cover "New message" and, in a
        // conversation with a doctor, the Send button.
        overlay: CareNavigatorOverlay(
          hidden: state.uri.path.startsWith(AppRoutes.patientMessages),
        ),
        destinations: destinations,
        drawer: const PatientDrawer(),
        sidebarExtras: const PatientDrawer(inSidebar: true),
        selectedDestinationFor: (branch) => branch < 5 ? branch : 0,
        resetBranchesOnSelect: const {2},
        compactBarBuilder: (context, selected, onSelected) =>
            PatientBottomNavigation(
              destinations: destinations,
              selectedIndex: selected,
              onSelected: onSelected,
            ),
      );
    },
    branches: [
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.patientHome,
            builder: (_, _) => const PatientHomeScreen(),
            routes: [
              GoRoute(
                path: 'calculators',
                builder: (_, _) => const HealthCalculatorsScreen(),
                routes: [
                  GoRoute(
                    path: 'bmi',
                    builder: (_, _) => const BodyMeasurementsScreen(),
                  ),
                  GoRoute(
                    path: 'ideal-weight',
                    builder: (_, _) => const IdealWeightScreen(),
                  ),
                  GoRoute(
                    path: 'body-fat',
                    builder: (_, _) => const BodyFatScreen(),
                  ),
                  GoRoute(
                    path: 'due-date',
                    builder: (_, _) => const DueDateScreen(),
                  ),
                  GoRoute(
                    path: 'ovulation',
                    builder: (_, _) => const OvulationScreen(),
                  ),
                ],
              ),
              GoRoute(
                path: 'converters',
                builder: (_, _) => const HealthConvertersScreen(),
                routes: [
                  for (final analyte in LabAnalyte.values)
                    GoRoute(
                      path: analyte.name,
                      builder: (_, _) => LabConverterScreen(analyte: analyte),
                    ),
                  GoRoute(
                    path: 'general',
                    builder: (_, _) => const GeneralConvertersScreen(),
                  ),
                ],
              ),
              GoRoute(
                path: 'emergency',
                builder: (_, _) => const EmergencyServicesScreen(),
              ),
              GoRoute(path: 'faq', builder: (_, _) => const FaqScreen()),
              GoRoute(path: 'vitals', builder: (_, _) => const VitalsScreen()),
              GoRoute(
                path: 'billing',
                builder: (_, _) => const PaymentsScreen(),
              ),
              GoRoute(
                path: 'notifications',
                builder: (_, _) => const NotificationsScreen(),
              ),
              GoRoute(
                path: 'home-visit',
                builder: (_, _) => const HomeVisitScreen(),
              ),
            ],
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.patientTimeline,
            builder: (_, state) => HealthRecordsScreen(
              startOnMedications:
                  state.uri.queryParameters['view'] == 'medications',
            ),
            routes: [
              GoRoute(
                path: 'imaging',
                builder: (_, _) => const RadiologyScreen(),
              ),
              GoRoute(
                path: 'allergies',
                builder: (_, _) => const AllergiesScreen(),
              ),
              GoRoute(
                path: 'sick-leave',
                redirect: (_, state) => state.uri
                    .replace(path: AppRoutes.patientDocuments)
                    .toString(),
              ),
              GoRoute(
                path: 'documents',
                builder: (_, state) => IssuedDocumentsScreen(
                  patientId: state.uri.queryParameters['patientId'],
                ),
              ),
              GoRoute(
                path: 'record/:id',
                builder: (_, state) =>
                    RecordDetailScreen(recordId: state.pathParameters['id']!),
              ),
            ],
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.patientBookLanding,
            builder: (_, state) => BookAppointmentLandingScreen(
              initialMode: state.uri.queryParameters['mode'] == 'virtual'
                  ? BookingLandingMode.virtual
                  : BookingLandingMode.general,
            ),
            routes: [
              GoRoute(
                path: 'clinic',
                builder: (_, _) => const ClinicSearchScreen(),
              ),
              GoRoute(
                path: 'doctor',
                builder: (_, state) => DoctorSearchScreen(
                  departmentId: state.uri.queryParameters['dept'],
                ),
              ),
              GoRoute(
                path: 'region',
                redirect: (_, _) => AppRoutes.patientFindClinic,
              ),
              GoRoute(
                path: 'history',
                builder: (_, _) => const AppointmentsScreen(),
                routes: [
                  GoRoute(
                    path: 'detail/:id',
                    builder: (_, state) => AppointmentDetailScreen(
                      appointmentId: state.pathParameters['id']!,
                      justBooked: state.uri.queryParameters['booked'] == '1',
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'specialties',
                builder: (_, _) => const SpecialtyGuideScreen(),
              ),
            ],
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.patientMessages,
            builder: (_, _) => const MessagesScreen(),
            routes: [
              GoRoute(
                path: ':staffId',
                builder: (_, state) => PatientMessageThreadPage(
                  staffId: state.pathParameters['staffId']!,
                  title: state.uri.queryParameters['name'],
                ),
              ),
            ],
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.patientServices,
            builder: (_, _) => const ServicesScreen(),
            routes: [
              GoRoute(
                path: 'detail/:id',
                builder: (_, state) =>
                    ServiceDetailScreen(id: state.pathParameters['id']!),
              ),
            ],
          ),
        ],
      ),
      // --- retained branches (Quick Access / drawer destinations) ----------
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.patientNutrition,
            builder: (_, _) => const _ReturnHome(child: NutritionScreen()),
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.patientSettings,
            builder: (_, _) => const _ReturnHome(child: ProfileScreen()),
            routes: [
              GoRoute(
                path: 'personal',
                builder: (_, _) => const PersonalInfoPage(),
              ),
              GoRoute(
                path: 'health',
                builder: (_, _) => const HealthDetailsPage(),
              ),
              GoRoute(
                path: 'preferences',
                builder: (_, _) => const PreferencesPage(),
              ),
              GoRoute(
                path: 'family',
                builder: (_, _) => const FamilyNetworkPage(),
                routes: [
                  GoRoute(
                    path: 'linked/:ownerId',
                    builder: (_, state) => LinkedAccountScreen(
                      ownerPatientId: state.pathParameters['ownerId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// Gives a retained ex-tab root page a back arrow to Home.
class _ReturnHome extends StatelessWidget {
  const _ReturnHome({required this.child, this.to = AppRoutes.patientHome});

  final Widget child;

  /// Where the back arrow goes when the page is the root of its stack.
  final String to;

  @override
  Widget build(BuildContext context) => ReturnHomeScope(
    onReturn: () => GoRouter.of(context).go(to),
    child: child,
  );
}

// ---------------------------------------------------------------------------
// Staff
// ---------------------------------------------------------------------------

/// The pages under a patient's chart (`.../:id/...`), wherever the chart is.
List<RouteBase> _chartPages() => [
  GoRoute(
    path: 'documents',
    builder: (_, state) => DocumentWorkspaceScreen(
      patientId: state.pathParameters['id']!,
      appointmentId: state.uri.queryParameters['appointmentId'],
    ),
  ),
  GoRoute(
    path: 'summary',
    builder: (_, state) =>
        PatientSummaryScreen(patientId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: 'dental',
    builder: (_, state) =>
        DentalChartScreen(patientId: state.pathParameters['id']!),
  ),
];

StatefulShellRoute _staffShell() {
  return StatefulShellRoute.indexedStack(
    // Tab order for every staff role: Home | Schedule | Patients | Chat |
    // Settings ([StaffTab]). The shared shell renders them on all window sizes.
    // Each branch keeps its own stack, so a
    // tab switch preserves the selected day, a search and the scroll offset.
    builder: (context, state, navigationShell) {
      final destinations = staffDestinations(context);
      return AppShell(
        navigationShell: navigationShell,
        contextHeader: const StaffPatientContextHeader(),
        // MyHealth AI; not on Chat, where it would cover Send.
        overlay: CareNavigatorOverlay(
          hidden: state.uri.path.startsWith(AppRoutes.staffChat),
        ),
        destinations: destinations,
        compactBarBuilder: (context, selected, onSelected) =>
            PatientBottomNavigation(
              destinations: destinations,
              selectedIndex: selected,
              onSelected: onSelected,
              centerIndex: null,
              collapseWhenCrowded: false,
            ),
      );
    },
    branches: [
      // Home — today's work, and the role tools reached from it.
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.staffDashboard,
            builder: (_, _) => const StaffDashboardScreen(),
            routes: [
              GoRoute(
                path: 'inbox',
                redirect: (_, state) =>
                    state.pathParameters['patientId'] == null
                    ? AppRoutes.staffChat
                    : Uri(
                        path:
                            '${AppRoutes.staffChat}/${state.pathParameters['patientId']}',
                        query: state.uri.hasQuery ? state.uri.query : null,
                      ).toString(),
                routes: [
                  GoRoute(
                    path: ':patientId',
                    builder: (_, state) => StaffMessageThreadPage(
                      patientId: state.pathParameters['patientId']!,
                      title: state.uri.queryParameters['name'],
                      ownerId: state.uri.queryParameters['owner'],
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'notifications',
                builder: (_, _) =>
                    const NotificationsScreen(topActions: StaffTopActions()),
              ),
            ],
          ),
          GoRoute(
            path: '/staff/documents',
            builder: (_, _) => const StaffDocumentsHub(),
          ),
          GoRoute(
            path: '/staff/care-tools',
            builder: (_, _) => const StaffCareToolsScreen(),
            routes: [
              GoRoute(
                path: 'bmi',
                builder: (_, _) => const BodyMeasurementsScreen(),
              ),
              GoRoute(
                path: 'ideal-weight',
                builder: (_, _) => const IdealWeightScreen(),
              ),
              GoRoute(
                path: 'body-fat',
                builder: (_, _) => const BodyFatScreen(),
              ),
              GoRoute(
                path: 'due-date',
                builder: (_, _) => const DueDateScreen(),
              ),
              GoRoute(
                path: 'ovulation',
                builder: (_, _) => const OvulationScreen(),
              ),
              for (final analyte in LabAnalyte.values)
                GoRoute(
                  path: analyte.name,
                  builder: (_, _) => LabConverterScreen(analyte: analyte),
                ),
            ],
          ),
          GoRoute(
            path: AppRoutes.staffTasks,
            builder: (_, _) => const TaskBoardScreen(),
            routes: [
              GoRoute(
                path: 'handover',
                builder: (_, _) => Consumer(
                  builder: (context, ref, _) => ref.watch(sharedModeProvider)
                      ? const SharedHandoverScreen()
                      : const HandoverScreen(),
                ),
              ),
              GoRoute(
                path: ':taskId',
                builder: (_, s) => Consumer(
                  builder: (context, ref, _) => ref.watch(sharedModeProvider)
                      ? SharedTaskScreen(id: s.pathParameters['taskId']!)
                      : TaskDetailScreen(id: s.pathParameters['taskId']!),
                ),
                routes: [
                  GoRoute(
                    path: 'source/:type/:sourceId',
                    builder: (_, s) => TaskSourceScreen(
                      task: s.pathParameters['taskId']!,
                      type: s.pathParameters['type']!,
                      source: s.pathParameters['sourceId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      // Schedule — this role's appointments or dated work.
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.staffSchedule,
            builder: (_, _) => const StaffRoleSchedule(),
            routes: [
              GoRoute(
                path: 'work',
                builder: (_, _) => Consumer(
                  builder: (context, ref, _) =>
                      ref.watch(sharedModeProvider) ||
                          [
                            StaffRole.receptionist,
                            StaffRole.pharmacist,
                          ].contains(ref.watch(currentStaffRoleProvider))
                      ? const WorkforceTimeOffScreen()
                      : const ScheduleWorkScreen(),
                ),
              ),
            ],
          ),
        ],
      ),
      // Patients — the access this role is allowed.
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.staffPatients,
            builder: (_, _) => const StaffRolePatients(),
            routes: [
              GoRoute(
                path: ':id',
                // Opened from a link, the chart is still gated by role.
                builder: (_, state) => StaffChartGate(
                  child: PatientChartScreen(
                    patientId: state.pathParameters['id']!,
                  ),
                ),
                routes: _chartPages(),
              ),
            ],
          ),
        ],
      ),
      // Chat — patient threads (clinicians) and team conversations.
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.staffChat,
            builder: (_, _) => const StaffRoleChat(),
            routes: [
              GoRoute(
                path: 'colleagues',
                builder: (_, _) => const TeamDirectoryScreen(),
              ),
              GoRoute(
                path: 'team/:threadId',
                builder: (_, state) =>
                    TeamThreadScreen(id: state.pathParameters['threadId']!),
              ),
              GoRoute(
                path: ':patientId',
                builder: (_, state) => StaffMessageThreadPage(
                  patientId: state.pathParameters['patientId']!,
                  title: state.uri.queryParameters['name'],
                  ownerId: state.uri.queryParameters['owner'],
                ),
              ),
            ],
          ),
        ],
      ),
      // Settings — profile and preferences.
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.staffProfile,
            builder: (_, _) => const StaffProfileScreen(),
            routes: [
              GoRoute(
                path: 'account',
                builder: (_, _) => const StaffAccountPage(),
              ),
              GoRoute(
                path: 'activity',
                builder: (_, _) => const StaffActivityScreen(),
              ),
              GoRoute(
                path: 'directory',
                builder: (_, _) => const StaffDirectoryScreen(),
              ),
              GoRoute(
                path: 'analytics',
                builder: (_, _) => const PanelAnalyticsScreen(),
              ),
              GoRoute(
                path: 'preferences',
                builder: (_, _) => const StaffPreferencesPage(),
              ),
            ],
          ),
          GoRoute(
            path: '/staff/activity',
            builder: (_, _) => const WorkforceActivityScreen(),
          ),
          GoRoute(
            path: '/staff/help',
            builder: (_, _) => const StaffHelpScreen(),
          ),
        ],
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Admin
// ---------------------------------------------------------------------------

StatefulShellRoute _adminShell() {
  return StatefulShellRoute.indexedStack(
    builder: (context, state, navigationShell) {
      final t = AppLocalizations.of(context)!;
      final arabic = Localizations.localeOf(context).languageCode == 'ar';
      final destinations = [
        AppDestination(
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
          label: t.navHome,
        ),
        AppDestination(
          icon: Icons.assignment_outlined,
          selectedIcon: Icons.assignment,
          label: arabic ? 'الطلبات' : 'Requests',
        ),
        AppDestination(
          icon: Icons.calendar_month_outlined,
          selectedIcon: Icons.calendar_month,
          label: arabic ? 'المواعيد' : 'Appointments',
        ),
        AppDestination(
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long,
          label: t.paymentsTitle,
        ),
        AppDestination(
          icon: Icons.settings_outlined,
          selectedIcon: Icons.settings,
          label: arabic ? 'الإعدادات' : 'Settings',
        ),
      ];
      return AppShell(
        navigationShell: navigationShell,
        overlay: const CareNavigatorOverlay(),
        destinations: destinations,
        compactBarBuilder: (_, selected, onSelected) => PatientBottomNavigation(
          destinations: destinations,
          selectedIndex: selected,
          onSelected: onSelected,
          centerIndex: null,
          collapseWhenCrowded: false,
        ),
      );
    },
    branches: [
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.adminDashboard,
            builder: (_, _) => const AdminHomeSwitch(),
            routes: [
              GoRoute(
                path: 'search',
                builder: (_, _) => const AdminGlobalSearchScreen(),
              ),
              GoRoute(
                path: 'notifications',
                builder: (_, _) =>
                    const NotificationsScreen(topActions: AdminTopActions()),
              ),
              GoRoute(
                path: 'home-visits',
                builder: (_, _) => const AdminHomeVisitsScreen(),
              ),
              GoRoute(
                path: 'referral-requests',
                redirect: (_, state) =>
                    state.uri.replace(path: AppRoutes.adminRequests).toString(),
              ),
              GoRoute(
                path: 'sick-leave-requests',
                redirect: (_, state) => state.uri
                    .replace(
                      path: AppRoutes.adminRequests,
                      queryParameters: {
                        ...state.uri.queryParameters,
                        'type': 'sick-leave',
                      },
                    )
                    .toString(),
              ),
              GoRoute(
                path: 'work',
                builder: (_, _) => const AdminWorkQueueScreen(),
              ),
            ],
          ),
          GoRoute(
            path: '/admin/work',
            builder: (_, state) => AdminUnifiedWorkScreen(
              filter: state.uri.queryParameters['filter'],
              item: state.uri.queryParameters['item'],
            ),
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.adminRequests,
            builder: (_, state) =>
                state.uri.queryParameters['type'] == 'sick-leave'
                ? const AdminSickLeaveRequestsScreen()
                : const AdminReferralRequestsScreen(),
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.adminAppointments,
            builder: (_, _) => const AdminAppointmentsScreen(),
          ),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(
            path: AppRoutes.adminBilling,
            builder: (_, state) => AdminPaymentsScreen(
              initialHistory: state.uri.queryParameters['view'] == 'history',
            ),
            routes: [
              GoRoute(
                path: 'invoices',
                builder: (_, _) => const AdminBillingScreen(),
              ),
              GoRoute(
                path: 'exceptions',
                builder: (_, _) => const AdminFinanceReportScreen(),
              ),
            ],
          ),
        ],
      ),
      StatefulShellBranch(
        initialLocation: AppRoutes.adminProfile,
        routes: [
          GoRoute(
            path: AppRoutes.adminUsers,
            builder: (_, _) => const UserManagementScreen(),
            routes: [
              GoRoute(
                path: ':person',
                builder: (_, state) =>
                    AdminPeopleProfileScreen(state.pathParameters['person']!),
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.adminDepartments,
            builder: (_, _) => const DepartmentsScreen(),
          ),
          GoRoute(
            path: '/admin/rooms',
            builder: (_, _) => const ClinicRoomsScreen(),
          ),
          GoRoute(
            path: '/admin/clinic',
            builder: (_, _) => const AdminHubScreen('clinic'),
            routes: [
              GoRoute(
                path: 'schedules',
                builder: (_, _) => const AdminStaffScheduleScreen(),
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.adminProfile,
            builder: (_, _) => const AdminProfileScreen(),
            routes: [
              GoRoute(
                path: 'account',
                builder: (_, _) => const AdminAccountPage(),
              ),
              GoRoute(path: 'audit', builder: (_, _) => const AuditLogScreen()),
              GoRoute(
                path: 'analytics',
                builder: (_, _) => const SystemAnalyticsScreen(),
              ),
              GoRoute(
                path: 'forecast',
                builder: (_, _) => const AdminForecastScreen(),
              ),
              GoRoute(path: 'ai', builder: (_, _) => const AiSettingsScreen()),
              GoRoute(
                path: 'document-policies',
                builder: (_, _) => const DocumentPoliciesScreen(),
              ),
              GoRoute(
                path: 'document-access',
                builder: (_, _) => const DocumentAccessScreen(),
              ),
              GoRoute(
                path: 'document-workspace',
                builder: (_, state) => DocumentWorkspaceScreen(
                  patientId: state.uri.queryParameters['patientId'] ?? '',
                ),
              ),
              GoRoute(
                path: 'ai-log',
                builder: (_, _) => const AdminAiLogScreen(),
              ),
              GoRoute(
                path: 'preferences',
                builder: (_, _) => const AdminPreferencesPage(),
              ),
              GoRoute(
                path: 'clinic-hours',
                builder: (_, _) => const ClinicHoursScreen(),
              ),
            ],
          ),
          GoRoute(
            path: '/admin/settings',
            builder: (_, _) => const AdminHubScreen('settings'),
            routes: [
              GoRoute(
                path: 'clinic',
                builder: (_, _) => const AdminConfigurationScreen('clinic'),
              ),
              GoRoute(
                path: 'integrations',
                builder: (_, _) =>
                    const AdminConfigurationScreen('integrations'),
              ),
              GoRoute(
                path: 'backup',
                builder: (_, _) => const AdminConfigurationScreen('backup'),
              ),
            ],
          ),
          GoRoute(
            path: '/admin/documents',
            builder: (_, _) => const AdminHubScreen('documents'),
            routes: [
              GoRoute(
                path: 'registry',
                builder: (_, _) => const AdminDocumentRegistryScreen(),
              ),
            ],
          ),
          GoRoute(
            path: '/admin/reports',
            builder: (_, _) => const AdminHubScreen('reports'),
            routes: [
              GoRoute(
                path: 'operations',
                builder: (_, _) => const AdminOperationsReportScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
