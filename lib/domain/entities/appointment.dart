library;

import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums.dart';

part 'appointment.freezed.dart';

@freezed
abstract class Appointment with _$Appointment {
  const factory Appointment({
    required String id,
    required String patientId,
    required String staffId,
    required DateTime slotStart,
    required DateTime slotEnd,
    required VisitType visitType,
    required AppointmentStatus status,
    required DateTime bookedAt,
    required int remindersSent,
    String? departmentId,
    String? reasonText,
    double? noShowRisk,
    RiskBand? riskBand,

    DateTime? calledInAt,

    DateTime? checkedInAt,

    String? outcomeNote,

    String? ticketTag,

    String? roomNumber,

    String? bookedForName,

    @Default(1) int version,
  }) = _Appointment;

  const Appointment._();

  bool get isUpcoming =>
      slotStart.isAfter(DateTime.now()) &&
      (status == AppointmentStatus.booked ||
          status == AppointmentStatus.confirmed);

  bool get isPast =>
      status == AppointmentStatus.completed ||
      status == AppointmentStatus.noShow ||
      (status != AppointmentStatus.inProgress &&
          slotEnd.isBefore(DateTime.now()));

  bool get isInProgress => status == AppointmentStatus.inProgress;

  bool get wasCalledIn => calledInAt != null;

  Duration get duration => slotEnd.difference(slotStart);
}
