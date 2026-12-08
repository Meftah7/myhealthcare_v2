library;

import '../../../app/router.dart';
import '../../../domain/entities/entities.dart';

enum AssistantAction {
  openAppointments('open_appointments'),
  openAppointmentHistory('open_appointment_history'),
  openPayments('open_payments'),
  openNutrition('open_nutrition'),

  bookAppointment('book_appointment'),

  openRecords('open_records'),

  uploadReport('upload_report'),

  openMessages('open_messages'),

  openMedications('open_medications'),

  openSickLeave('open_sick_leave'),

  openProfile('open_profile');

  const AssistantAction(this.id);

  final String id;

  static AssistantAction? fromId(Object? id) {
    for (final action in values) {
      if (action.id == id) return action;
    }
    return null;
  }

  String label({required bool arabic}) => switch (this) {
    openAppointments => arabic ? 'حجز موعد' : 'Book Appointment',
    openAppointmentHistory => arabic ? 'فتح المواعيد' : 'Open appointments',
    openPayments => arabic ? 'فتح المدفوعات' : 'Open payments',
    openNutrition => arabic ? 'فتح التغذية' : 'Open Nutrition',
    bookAppointment => arabic ? 'احجز موعدًا' : 'Book an appointment',
    openRecords => arabic ? 'فتح السجلات' : 'Open Records',
    uploadReport => arabic ? 'رفع تقرير' : 'Upload report',
    openMessages => arabic ? 'راسل طبيبك' : 'Message my doctor',
    openMedications => arabic ? 'فتح الأدوية' : 'Open Medications',
    openSickLeave => arabic ? 'فتح المستندات' : 'Open Documents',
    openProfile => arabic ? 'فتح ملفي الشخصي' : 'Open My Profile',
  };

  String? get route => switch (this) {
    openAppointments => AppRoutes.patientBookLanding,
    openAppointmentHistory => AppRoutes.patientAppointmentHistory,
    openPayments => AppRoutes.patientBilling,
    openNutrition => AppRoutes.patientNutrition,
    bookAppointment => AppRoutes.patientBookLanding,
    openRecords => AppRoutes.patientTimeline,
    uploadReport => null,
    openMessages => AppRoutes.patientMessages,
    openMedications => AppRoutes.patientMedications,
    openSickLeave => AppRoutes.patientDocuments,
    openProfile => AppRoutes.patientSettings,
  };
}

bool canOfferAssistantAction(User? user, AssistantAction action) {
  if (user == null || !user.isPatient || !user.isActive) return false;
  final route = action.route;
  return route == null || canAccessLocation(route, user.role);
}
