library;

import '../enums.dart';

enum Permission {
  viewOwnHealthData,
  updateProfile,
  bookAppointments,
  payBills,
  messageCareTeam,
  manageProxyGrants,
  uploadDocuments,
  requestRecordCorrection,
  requestHomeVisit,

  readPatientChart,
  writeClinicalRecord,
  prescribe,
  issueSickLeave,
  runConsultation,
  manageOwnSchedule,
  manageWalkInQueue,
  acknowledgeRiskFlags,
  useClinicalScribe,
  requestReferral,

  signEncounter,

  reviewResults,

  manageTasks,

  manageUsers,
  manageDepartments,
  manageBilling,

  refundPayments,
  manageSettings,
  readAuditLog,
  broadcastNotifications,
  decideReferrals,
  decideHomeVisits,

  decideSickLeave,
  manageCareTeams,
  manageClinicSchedules,
  viewOperationalReports,

  prepareDocument,
  issueAdministrativeDocument,
  reprintApprovedDocument,
  manageDocumentTemplates,
  assignOperationalWork,
  revokeDocument,
  signClinicalDocument,

  bookForPatients,

  checkInPatients,

  confirmDocumentCopy,

  dispenseMedication,

  recordDentalChart,
}

abstract final class RolePermissions {
  static const patient = <Permission>{
    Permission.viewOwnHealthData,
    Permission.updateProfile,
    Permission.bookAppointments,
    Permission.payBills,
    Permission.messageCareTeam,
    Permission.manageProxyGrants,
    Permission.uploadDocuments,
    Permission.requestRecordCorrection,
    Permission.requestHomeVisit,
  };

  static const nurse = <Permission>{
    Permission.readPatientChart,
    Permission.writeClinicalRecord,
    Permission.runConsultation,
    Permission.manageOwnSchedule,
    Permission.manageWalkInQueue,
    Permission.acknowledgeRiskFlags,
    Permission.messageCareTeam,
    Permission.manageTasks,
  };

  static const doctor = <Permission>{
    ...nurse,
    Permission.prescribe,
    Permission.issueSickLeave,
    Permission.useClinicalScribe,
    Permission.requestReferral,
    Permission.signEncounter,
    Permission.reviewResults,
  };

  static const dentist = <Permission>{
    ...nurse,
    Permission.prescribe,
    Permission.issueSickLeave,
    Permission.useClinicalScribe,
    Permission.requestReferral,
    Permission.signEncounter,
    Permission.recordDentalChart,
  };

  static const receptionist = <Permission>{
    Permission.bookForPatients,
    Permission.checkInPatients,
    Permission.confirmDocumentCopy,
    Permission.messageCareTeam,
    Permission.manageTasks,
  };

  static const pharmacist = <Permission>{
    Permission.dispenseMedication,
    Permission.messageCareTeam,
    Permission.manageTasks,
  };

  static const unassignedStaff = <Permission>{};

  static Set<Permission> forStaff(StaffRole? role) => switch (role) {
    StaffRole.doctor => doctor,
    StaffRole.nurse => nurse,
    StaffRole.dentist => dentist,
    StaffRole.receptionist => receptionist,
    StaffRole.pharmacist => pharmacist,
    null => unassignedStaff,
  };

  static const admin = <Permission>{
    Permission.manageUsers,
    Permission.manageDepartments,
    Permission.manageBilling,
    Permission.refundPayments,
    Permission.manageSettings,
    Permission.readAuditLog,
    Permission.broadcastNotifications,
    Permission.decideReferrals,
    Permission.decideHomeVisits,
    Permission.decideSickLeave,
    Permission.manageCareTeams,
    Permission.manageClinicSchedules,
    Permission.viewOperationalReports,
  };

  static Set<Permission> forRole(UserRole role, {StaffRole? staffRole}) =>
      switch (role) {
        UserRole.patient => patient,
        UserRole.staff => forStaff(staffRole),
        UserRole.admin => admin,
      };
}
