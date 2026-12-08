library;

enum UserRole { patient, staff, admin }

enum StaffRole {
  doctor('Doctor'),
  nurse('Nurse'),
  receptionist('Receptionist'),
  pharmacist('Pharmacist'),
  dentist('Dentist');

  const StaffRole(this.jobTitle);

  final String jobTitle;

  bool get takesAppointments => this == doctor || this == dentist;

  static const _aliases = {'consultant': StaffRole.doctor};

  static StaffRole? parse(String? jobTitle) {
    final key = jobTitle?.trim().toLowerCase();
    if (key == null || key.isEmpty) return null;
    for (final r in values) {
      if (r.jobTitle.toLowerCase() == key) return r;
    }
    return _aliases[key];
  }
}

enum DentalEntryKind { observation, planned, completed }

enum DispenseOutcome { dispensed, partial, held, clarificationRequested }

enum PresenceStatus { onDuty, inConsultation, onBreak, offShift }

enum Gender { female, male, other, undisclosed }

enum AppointmentStatus {
  booked,
  confirmed,
  inProgress,
  completed,
  cancelled,
  noShow,
  checkedIn,
}

enum WalkInStatus { waiting, called, inProgress, done, cancelled }

enum ReferralRequestStatus {
  pending,
  clarificationRequested,
  accepted,
  arranged,
  actioned,
  rejected,
  closed,
}

enum WorkPriority { routine, priority, urgent }

enum ReferralUrgency { routine, urgent, emergency }

enum ResultReviewStatus { unassigned, assigned, inReview, resolved, escalated }

enum VerificationStatus { unverified, verified, corrected }

enum VisitType {
  newPatient,
  followUp,
  routineCheckup,
  chronicCareReview,
  urgentCare,
  procedure,
  vaccination,
  labOnly,
}

enum RiskBand { low, medium, high }

enum RecordType {
  visitNote,
  labResult,
  imaging,
  prescription,
  vaccination,
  discharge,
  referral,
}

enum AbnormalFlag { normal, low, high, critical, unknown }

enum TaskKind {
  followUpDue,
  unreviewedAbnormalLab,
  unsignedNote,
  medicationReview,
  referralAction,
  other,
}

enum TaskStatus { open, inProgress, done, dismissed, waiting, blocked }

enum RiskFlagKind {
  abnormalVitals,
  abnormalLab,
  medicationGap,
  overdueFollowUp,
  other,
}

enum Severity { info, warning, urgent }

enum FlagSource { rule, ai }

enum ReminderKind { standard, escalated, confirmRequest }

enum ReminderChannel { push, inApp, sms, email }

enum ReminderDeliveryStatus { queued, delivered, failed, suppressed }

enum InvoiceStatus { pending, paid, cancelled, refunded }

enum PaymentKind { invoiceCharge, walletTopUp, refund }

enum PaymentMethodKind { card, savedCard, wallet, offline }

enum PaymentStatus { initiated, authorized, settled, failed, voided }

enum ImportReviewStatus { notRequired, pendingReview, reviewed, rejected }

enum HomeVisitStatus { requested, scheduled, completed, declined, cancelled }

enum SickLeaveStatus { requested, approved, rejected }

enum WalletTransactionType { topUp, redemption, refund }

enum FamilyLinkPermission { viewOnly, manage }

enum FamilyLinkStatus { pending, accepted }

enum NotificationCategory {
  appointment,
  billing,
  labResult,
  prescription,
  message,
  system,
}

enum FeedbackCategory { bug, featureRequest, generalFeedback, complaint }

enum FeedbackStatus { open, resolved }

enum AiFeature { careNavigator, clinicalScribe, patientSummary }
