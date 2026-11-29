/// The only places the patient assistant can send someone: a short allowlist
/// of action ids. The report AI may suggest an id (services/report_ai
/// `ACTION_IDS`); the app owns everything else — the route or action, the
/// button label, the permission check — and navigates only when the patient
/// taps. The AI never supplies a route or URL, and no action books a visit,
/// submits a form or changes patient data.
library;

import '../../../app/router.dart';
import '../../../domain/entities/entities.dart';

enum AssistantAction {
  /// The Book Appointment tab (choose a clinician, see available times).
  openAppointments('open_appointments'),
  openAppointmentHistory('open_appointment_history'),
  openPayments('open_payments'),
  openNutrition('open_nutrition'),

  /// Booking: choose a clinic or doctor, then a time (nothing is booked
  /// until the patient confirms there).
  bookAppointment('book_appointment'),

  /// Health Records (saved reports).
  openRecords('open_records'),

  /// Pick a PDF; it is saved to Records and summarized in the chat.
  uploadReport('upload_report'),

  /// Messages with the doctors the patient has seen.
  openMessages('open_messages'),

  /// Current and past medicines (Health Records, Medications view).
  openMedications('open_medications'),

  /// Sick-leave certificates.
  openSickLeave('open_sick_leave'),

  /// My Profile: personal details, password and preferences.
  openProfile('open_profile');

  const AssistantAction(this.id);

  /// The id the report AI may suggest.
  final String id;

  /// The action for an id from the report AI; unknown ids are ignored.
  static AssistantAction? fromId(Object? id) {
    for (final action in values) {
      if (action.id == id) return action;
    }
    return null;
  }

  /// The button label, in the language of the reply it belongs to.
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

  /// The screen it opens; null for an in-place action (upload).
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

/// Whether [user] may be offered (and may run) [action]: an active patient,
/// and a destination the router would let them open. Checked when the
/// button is shown and again when it is tapped.
bool canOfferAssistantAction(User? user, AssistantAction action) {
  if (user == null || !user.isPatient || !user.isActive) return false;
  final route = action.route;
  return route == null || canAccessLocation(route, user.role);
}
