library;

import '../../core/data/contracts.dart';
import '../../core/result.dart';
import '../entities/entities.dart';
import '../enums.dart';

class DraftMedicationData {
  const DraftMedicationData({
    required this.name,
    this.dose,
    this.frequency,
    this.orderedUnits,
  });

  final String name;
  final String? dose;
  final String? frequency;
  final int? orderedUnits;
}

class EncounterDraftData {
  const EncounterDraftData({
    required this.appointmentId,
    required this.patientId,
    required this.authorStaffId,
    this.note = '',
    this.medications = const [],
    this.referralRequested = false,
    this.version = 1,
    this.updatedAt,
  });

  final String appointmentId;
  final String patientId;
  final String authorStaffId;
  final String note;
  final List<DraftMedicationData> medications;
  final bool referralRequested;
  final int version;
  final DateTime? updatedAt;
}

abstract interface class EncounterDraftRepository {
  Future<Result<EncounterDraftData?>> forAppointment(String appointmentId);

  Future<Result<EncounterDraftData>> save(
    EncounterDraftData draft, {
    int? expectedVersion,
  });

  Future<Result<void>> discard(String appointmentId);
}

class SignedNote {
  const SignedNote({
    required this.id,
    required this.appointmentId,
    required this.patientId,
    required this.authorStaffId,
    required this.body,
    required this.signedAt,
    this.amendments = const [],
  });

  final String id;
  final String appointmentId;
  final String patientId;
  final String authorStaffId;
  final String body;
  final DateTime signedAt;

  final List<NoteAmendment> amendments;
}

class NoteAmendment {
  const NoteAmendment({
    required this.id,
    required this.signedNoteId,
    required this.authorStaffId,
    required this.body,
    required this.amendedAt,
  });

  final String id;
  final String signedNoteId;
  final String authorStaffId;
  final String body;
  final DateTime amendedAt;
}

class FinalizeEncounter {
  const FinalizeEncounter({
    required this.appointmentId,
    required this.staffId,
    this.note = '',
    this.medications = const [],
    this.outcomeNote,
  });

  final String appointmentId;
  final String staffId;
  final String note;
  final List<DraftMedicationData> medications;
  final String? outcomeNote;
}

abstract interface class EncounterRepository {
  Future<Result<SignedNote>> finalize(
    FinalizeEncounter request, {
    IdempotencyKey? idempotencyKey,
  });

  Future<Result<SignedNote?>> signedNoteFor(String appointmentId);

  Future<Result<NoteAmendment>> amend({
    required String signedNoteId,
    required String staffId,
    required String body,
  });
}

class NewWalkInTicket {
  const NewWalkInTicket({
    required this.patientId,
    required this.departmentId,
    required this.createdByStaffId,
    this.reason,
    this.sourceAppointmentId,
  });

  final String patientId;
  final String departmentId;
  final String createdByStaffId;
  final String? reason;
  final String? sourceAppointmentId;
}

abstract interface class WalkInTicketRepository {
  Future<Result<WalkInTicket>> create(
    NewWalkInTicket request, {
    IdempotencyKey? idempotencyKey,
  });

  Future<Result<List<WalkInTicket>>> forDepartment(
    String departmentId, {
    bool openOnly = false,
  });

  Future<Result<List<WalkInTicket>>> forPatient(String patientId);

  Future<Result<WalkInTicket>> byId(String id);

  Future<Result<WalkInTicket>> claim({
    required String id,
    required String doctorId,
    required String resultAppointmentId,
    int? expectedVersion,
  });

  Future<Result<WalkInTicket>> resolve(String id);

  Future<Result<void>> resolveByAppointment(String appointmentId);

  Future<Result<WalkInTicket>> cancel(String id);
}

class NewReferralRequest {
  const NewReferralRequest({
    required this.patientId,
    required this.requestedByStaffId,
    required this.reason,
    this.appointmentId,
  });

  final String patientId;
  final String requestedByStaffId;
  final String reason;
  final String? appointmentId;
}

abstract interface class ReferralRequestRepository {
  Future<Result<ReferralRequest>> create(
    NewReferralRequest request, {
    IdempotencyKey? idempotencyKey,
  });

  Future<Result<List<ReferralRequest>>> pending();

  Future<Result<List<ReferralRequest>>> reviewed();

  Future<Result<ReferralRequest>> acceptForBooking({
    required String id,
    required String departmentId,
    required int expectedVersion,
    String? specialistId,
  });

  Future<Result<List<ReferralRequest>>> forPatient(String patientId);

  Future<Result<ReferralRequest?>> pendingForAppointment(String appointmentId);

  Future<Result<ReferralRequest>> decide({
    required String id,
    required ReferralRequestStatus status,
    required String adminId,
    String? note,
    int? expectedVersion,
  });

  Future<Result<ReferralRequest>> transition({
    required String id,
    required ReferralRequestStatus status,
    required String actorId,
    required String ownerStaffId,
    String? coverageStaffId,
    String? handoverNote,
    DateTime? dueAt,
    WorkPriority? priority,
    int? expectedVersion,
  });

  Future<Result<ReferralRequest>> handover({
    required String id,
    required String actorId,
    required String newOwnerId,
    required String note,
    int? expectedVersion,
  });
}
