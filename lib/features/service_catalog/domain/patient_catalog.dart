library;

import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../core/ui/patient/patient_components.dart';
import '../../../l10n/app_localizations.dart';

enum CatalogAccess { signedIn }

enum CatalogScope { core, supplementary, planned }

enum CatalogStatus { available, unavailable }

enum CatalogActionKind {
  route,

  explainReport,

  feedback,

  emergency,

  selectHospital,

  futureWork,

  serviceDetail,

  unavailable,
}

enum QuickAccessGroup { records, care }

class CatalogItem {
  const CatalogItem({
    required this.id,
    required this.title,
    required this.icon,
    required this.action,
    this.route,
    this.description,
    this.accent = PatientAccent.blue,
    this.access = CatalogAccess.signedIn,
    this.scope = CatalogScope.core,
    this.status = CatalogStatus.available,
    this.illustration,
    this.illustrationWidthFactor,
  });

  final String id;
  final String Function(AppLocalizations t) title;
  final String Function(AppLocalizations t)? description;
  final IconData icon;
  final PatientAccent accent;
  final CatalogActionKind action;

  final String? route;
  final CatalogAccess access;
  final CatalogScope scope;
  final CatalogStatus status;

  final String? illustration;

  final double? illustrationWidthFactor;

  bool get isAvailable =>
      status == CatalogStatus.available && scope != CatalogScope.planned;

  bool get isFutureWork => scope != CatalogScope.core;
}

abstract final class PatientCatalog {
  static final records = CatalogItem(
    id: 'records',
    title: (t) => t.paHealthRecords,
    description: (t) => t.paHealthRecordsDesc,
    icon: Icons.folder_shared_outlined,
    action: CatalogActionKind.route,
    route: AppRoutes.patientTimeline,
  );
  static final documents = CatalogItem(
    id: 'documents',
    title: (t) => t.paDocuments,
    description: (t) => t.paDocumentsDesc,
    icon: Icons.description_outlined,
    action: CatalogActionKind.route,
    route: AppRoutes.patientDocuments,
  );

  static final explainReport = CatalogItem(
    id: 'explain-report',
    title: (t) => t.paExplainReport,
    description: (t) => t.paExplainReportDesc,
    icon: Icons.auto_awesome_outlined,
    action: CatalogActionKind.explainReport,
    illustration: 'assets/images/explain-report-illustration.png',
  );
  static final medications = CatalogItem(
    id: 'medications',
    title: (t) => t.paMedications,
    icon: Icons.medication_outlined,
    action: CatalogActionKind.route,
    route: AppRoutes.patientMedications,
  );
  static final imaging = CatalogItem(
    id: 'imaging',
    title: (t) => t.imagingTitle,
    icon: Icons.image_search_outlined,
    action: CatalogActionKind.route,
    route: AppRoutes.patientImaging,
  );
  static final allergies = CatalogItem(
    id: 'allergies',
    title: (t) => t.allergiesLabel,
    icon: Icons.warning_amber_rounded,
    accent: PatientAccent.amber,
    action: CatalogActionKind.route,
    route: AppRoutes.patientAllergies,
  );
  static final bookAppointment = CatalogItem(
    id: 'book-appointment',
    title: (t) => t.paBookAppointment,
    description: (t) => t.paBookAppointmentDesc,
    icon: Icons.calendar_month_outlined,
    action: CatalogActionKind.route,
    route: AppRoutes.patientBookLanding,
    illustration: 'assets/images/book-appointment-illustration.png',
    illustrationWidthFactor: 0.6,
  );
  static final visitedDoctors = CatalogItem(
    id: 'visited-doctors',
    title: (t) => t.visitedDoctorsTitle,
    icon: Icons.groups_outlined,
    action: CatalogActionKind.route,
    route: AppRoutes.patientVisitedDoctors,
  );
  static final findDoctor = CatalogItem(
    id: 'find-doctor',
    title: (t) => t.paFindDoctor,
    description: (t) => t.paFindDoctorDesc,
    icon: Icons.person_search_outlined,
    action: CatalogActionKind.route,
    route: AppRoutes.patientFindDoctor,
  );

  static final nutrition = CatalogItem(
    id: 'nutrition',
    title: (t) => t.navNutrition,
    icon: Icons.restaurant_outlined,
    accent: PatientAccent.green,
    action: CatalogActionKind.route,
    route: AppRoutes.patientNutrition,
    scope: CatalogScope.core,
  );
  static final messages = CatalogItem(
    id: 'messages',
    title: (t) => t.messagesTitle,
    icon: Icons.forum_outlined,
    action: CatalogActionKind.route,
    route: AppRoutes.patientMessages,
    scope: CatalogScope.core,
  );
  static final notifications = CatalogItem(
    id: 'notifications',
    title: (t) => t.paNotifications,
    icon: Icons.notifications_none,
    accent: PatientAccent.amber,
    action: CatalogActionKind.route,
    route: AppRoutes.patientNotifications,
    scope: CatalogScope.core,
  );
  static final homeVisits = CatalogItem(
    id: 'home-visits',
    title: (t) => t.homeVisitsTitle,
    description: (t) => t.paHomeVisitsDesc,
    icon: Icons.add_home_outlined,
    accent: PatientAccent.green,
    action: CatalogActionKind.route,
    route: AppRoutes.patientHomeVisit,
    scope: CatalogScope.supplementary,
    illustration: 'assets/images/home-visits-illustration.png',
  );
  static final billing = CatalogItem(
    id: 'billing',
    title: (t) => t.paBillingPayments,
    icon: Icons.payments_outlined,
    action: CatalogActionKind.route,
    route: AppRoutes.patientBilling,
    scope: CatalogScope.core,
  );
  static final family = CatalogItem(
    id: 'family',
    title: (t) => t.paFamilyLinked,
    icon: Icons.family_restroom_outlined,
    accent: PatientAccent.green,
    action: CatalogActionKind.route,
    route: AppRoutes.patientProfileFamily,
    scope: CatalogScope.core,
  );
  static final feedback = CatalogItem(
    id: 'feedback',
    title: (t) => t.feedbackTitle,
    icon: Icons.rate_review_outlined,
    accent: PatientAccent.amber,
    action: CatalogActionKind.feedback,
    scope: CatalogScope.core,
  );
  static final emergency = CatalogItem(
    id: 'emergency',
    title: (t) => t.htEmergencyTitle,
    description: (t) => t.paEmergencyServicesDesc,
    icon: Icons.emergency_outlined,
    accent: PatientAccent.blue,
    action: CatalogActionKind.emergency,
    scope: CatalogScope.supplementary,
  );
  static final selectHospital = CatalogItem(
    id: 'select-hospital',
    title: (t) => t.htSelectHospital,
    description: (t) => t.htNoHospitals,
    icon: Icons.local_hospital_outlined,
    action: CatalogActionKind.selectHospital,
    scope: CatalogScope.planned,
    status: CatalogStatus.unavailable,
  );
  static final calculators = CatalogItem(
    id: 'calculators',
    title: (t) => t.paHealthCalculators,
    description: (t) => t.paHealthCalculatorsDesc,
    icon: Icons.calculate_outlined,
    accent: PatientAccent.green,
    action: CatalogActionKind.route,
    route: AppRoutes.patientCalculators,
    scope: CatalogScope.core,
  );
  static final converters = CatalogItem(
    id: 'converters',
    title: (t) => t.paHealthConverters,
    description: (t) => t.paHealthConvertersDesc,
    icon: Icons.swap_horiz,
    accent: PatientAccent.amber,
    action: CatalogActionKind.route,
    route: AppRoutes.patientConverters,
    scope: CatalogScope.supplementary,
  );
  static final specialtyGuide = CatalogItem(
    id: 'specialty-guide',
    title: (t) => t.paSpecialtyGuideTitle,
    description: (t) => t.paSpecialtyGuideIntro,
    icon: Icons.health_and_safety_outlined,
    action: CatalogActionKind.route,
    route: AppRoutes.patientSpecialtyGuide,
  );

  static final virtualCare = CatalogItem(
    id: 'virtual-care',
    title: (t) => t.paVirtualCare,
    description: (t) => t.paVirtualCareDesc,
    icon: Icons.video_camera_front_outlined,
    action: CatalogActionKind.route,
    route: '${AppRoutes.patientBookLanding}?mode=virtual',
    scope: CatalogScope.supplementary,
    illustration: 'assets/images/virtual-care-illustration.png',
  );

  static CatalogItem _planned(
    String id,
    String Function(AppLocalizations t) title,
    IconData icon,
  ) => CatalogItem(
    id: id,
    title: title,
    icon: icon,
    accent: PatientAccent.neutral,
    action: CatalogActionKind.futureWork,
    scope: CatalogScope.planned,
  );

  static CatalogItem _plannedDetail(
    String id,
    String Function(AppLocalizations t) title,
    IconData icon,
  ) => CatalogItem(
    id: id,
    title: title,
    icon: icon,
    accent: PatientAccent.neutral,
    action: CatalogActionKind.serviceDetail,
    route: AppRoutes.patientServiceDetail(id),
    scope: CatalogScope.planned,
  );

  static final healthTrackers = CatalogItem(
    id: 'health-trackers',
    title: (t) => t.paHealthTrackers,
    icon: Icons.favorite_border_rounded,
    action: CatalogActionKind.serviceDetail,
    route: AppRoutes.patientServiceDetail('health-trackers'),
    scope: CatalogScope.supplementary,
  );

  static final completeCheckup = _plannedDetail(
    'complete-checkup',
    (t) => t.paCompleteCheckup,
    Icons.health_and_safety_outlined,
  );
  static final eReferral = _plannedDetail(
    'e-referral',
    (t) => t.paEReferral,
    Icons.forward_to_inbox_outlined,
  );
  static final bloodDonation = _plannedDetail(
    'blood-donation',
    (t) => t.paBloodDonation,
    Icons.bloodtype_outlined,
  );
  static final wearables = _plannedDetail(
    'wearables',
    (t) => t.paWearables,
    Icons.watch_outlined,
  );
  static final waterTracking = _plannedDetail(
    'water-tracking',
    (t) => t.paWaterTracking,
    Icons.water_drop_outlined,
  );
  static final pharmacy = _planned(
    'pharmacy',
    (t) => t.paPharmacy,
    Icons.local_pharmacy_outlined,
  );

  static final weather = _planned(
    'weather',
    (t) => t.paWeather,
    Icons.wb_sunny_outlined,
  );
  static final news = _planned(
    'news',
    (t) => t.paNews,
    Icons.newspaper_outlined,
  );

  static final quickTools = [
    findDoctor,
    bookAppointment,
    documents,
    explainReport,
  ];

  static final promotions = [
    bookAppointment,
    explainReport,
    virtualCare,
    homeVisits,
  ];

  static final quickAccess = <QuickAccessGroup, List<CatalogItem>>{
    QuickAccessGroup.records: [
      records,
      documents,
      explainReport,
      nutrition,
      medications,
    ],
    QuickAccessGroup.care: [
      findDoctor,
      bookAppointment,
      visitedDoctors,
      messages,
      notifications,
      homeVisits,
    ],
  };

  static final drawerTools = [family, billing, feedback];

  static final services = [
    records,
    documents,
    nutrition,
    specialtyGuide,
    eReferral,
    healthTrackers,
    wearables,
    pharmacy,
    weather,
    news,
  ];
}
