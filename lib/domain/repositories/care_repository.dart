library;

import '../../core/data/contracts.dart';
import '../../core/result.dart';
import '../entities/entities.dart';
import '../enums.dart';
import 'notification_repository.dart';

class NewSickLeave {
  const NewSickLeave({
    required this.patientId,
    required this.issuedByStaffId,
    required this.diagnosis,
    required this.fromDate,
    required this.toDate,
    this.appointmentId,
    this.notes,
  });

  final String patientId;
  final String issuedByStaffId;
  final String diagnosis;
  final DateTime fromDate;
  final DateTime toDate;
  final String? appointmentId;
  final String? notes;
}

abstract interface class SickLeaveRepository {
  Future<Result<List<SickLeaveCertificate>>> forPatient(String patientId);

  Future<Result<List<SickLeaveCertificate>>> issuedBy(String staffId);

  Future<Result<SickLeaveCertificate>> byId(String id);

  Future<Result<List<SickLeaveCertificate>>> forAppointment(
    String appointmentId,
  );

  Future<Result<SickLeaveCertificate>> request(NewSickLeave certificate);

  Future<Result<List<SickLeaveCertificate>>> requests({
    SickLeaveStatus status = SickLeaveStatus.requested,
  });

  Future<Result<SickLeaveCertificate>> approve(String id);

  Future<Result<SickLeaveCertificate>> reject(
    String id, {
    required String reason,
  });
}

abstract interface class CareMessageRepository {
  Future<Result<List<CareThread>>> threadsForPatient(String patientId);

  Future<Result<List<CareThread>>> threadsForStaff(String staffId);

  Future<Result<List<CareMessage>>> thread({
    required String patientId,
    required String staffId,
  });

  Future<Result<CareMessage>> send({
    required String patientId,
    required String staffId,
    required bool fromStaff,
    required String body,
    IdempotencyKey? idempotencyKey,
    List<NewNotification> notify = const [],
  });

  Future<Result<List<CareMessage>>> awaitingReply({String? staffId});

  Future<Result<void>> markRead({
    required String patientId,
    required String staffId,
    required bool readerIsStaff,
  });
}

class NewHomeVisitRequest {
  const NewHomeVisitRequest({
    required this.patientId,
    required this.addressText,
    required this.preferredDate,
    required this.reasonText,
    this.departmentId,
  });

  final String patientId;
  final String addressText;
  final DateTime preferredDate;
  final String reasonText;
  final String? departmentId;
}

abstract interface class HomeVisitRepository {
  Future<Result<List<HomeVisitRequest>>> forPatient(String patientId);
  Future<Result<List<HomeVisitRequest>>> all({HomeVisitStatus? status});
  Future<Result<HomeVisitRequest>> byId(String id);
  Future<Result<HomeVisitRequest>> create(
    NewHomeVisitRequest request, {
    IdempotencyKey? idempotencyKey,
  });

  Future<Result<HomeVisitRequest>> decide({
    required String id,
    required HomeVisitStatus status,
    int? expectedVersion,
    List<NewNotification> notify = const [],
    String? assignedStaffId,
    String? decisionNote,
  });

  Future<Result<HomeVisitRequest>> cancel({
    required String id,
    required String patientId,
    int? expectedVersion,
  });
}
