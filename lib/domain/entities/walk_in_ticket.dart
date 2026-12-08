library;

import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums.dart';

part 'walk_in_ticket.freezed.dart';

@freezed
abstract class WalkInTicket with _$WalkInTicket {
  const factory WalkInTicket({
    required String id,
    required String patientId,
    required String departmentId,
    required String ticketTag,
    required WalkInStatus status,
    required String createdByStaffId,
    required DateTime createdAt,
    String? reason,
    String? sourceAppointmentId,
    String? claimedByStaffId,
    String? resultAppointmentId,
    DateTime? resolvedAt,
    @Default(1) int version,
  }) = _WalkInTicket;

  const WalkInTicket._();

  bool get isOpen =>
      status == WalkInStatus.waiting || status == WalkInStatus.called;
}
