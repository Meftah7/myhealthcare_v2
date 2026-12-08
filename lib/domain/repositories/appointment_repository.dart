library;

import '../../core/data/contracts.dart';
import '../../core/result.dart';
import '../entities/entities.dart';
import '../enums.dart';
import 'notification_repository.dart';

class SlotDemandStat {
  const SlotDemandStat({
    required this.weekday,
    required this.hour,
    required this.booked,
    required this.attended,
    required this.noShows,
    this.avgWaitMinutes,
  });

  final int weekday;
  final int hour;

  final int booked;
  final int attended;
  final int noShows;

  final double? avgWaitMinutes;

  double? get attendanceRate {
    final resolved = attended + noShows;
    return resolved == 0 ? null : attended / resolved;
  }
}

const maxSummaryStaff = 50;
const maxSummaryDays = 21;

class OpenSlot {
  const OpenSlot({
    required this.staffId,
    required this.start,
    required this.end,
    this.resourceId,
    this.capacity = 1,
    this.version = 1,
  });

  final String staffId;
  final DateTime start;
  final DateTime end;
  final String? resourceId;
  final int capacity;
  final int version;
}

class StaffAvailabilitySummary {
  const StaffAvailabilitySummary({
    required this.staffId,
    required this.windowDays,
    required this.openSlotCount,
    required this.hasSchedule,
    this.nextSlot,
  });

  final String staffId;

  final int windowDays;

  final int openSlotCount;

  final bool hasSchedule;

  final OpenSlot? nextSlot;
}

class ScheduleResource {
  const ScheduleResource({
    required this.id,
    required this.staffId,
    required this.slotDuration,
    required this.capacity,
    required this.version,
  });

  final String id;
  final String staffId;
  final Duration slotDuration;
  final int capacity;
  final int version;
}

class AvailabilityException {
  const AvailabilityException({
    required this.id,
    required this.staffId,
    required this.start,
    required this.end,
    this.reason,
    this.version = 1,
  });

  final String id;
  final String staffId;
  final DateTime start;
  final DateTime end;
  final String? reason;
  final int version;
}

class BookingReservation {
  const BookingReservation({
    required this.resourceId,
    required this.start,
    required this.end,
    required this.capacity,
    required this.resourceVersion,
  });

  final String resourceId;
  final DateTime start;
  final DateTime end;
  final int capacity;
  final int resourceVersion;
}

class AppointmentChangePolicy {
  const AppointmentChangePolicy({
    this.minimumNotice = const Duration(hours: 2),
  });

  final Duration minimumNotice;
}

class BookingRequest {
  const BookingRequest({
    required this.patientId,
    required this.staffId,
    required this.start,
    required this.end,
    required this.visitType,
    this.departmentId,
    this.reasonText,
    this.referralRequestId,
    this.noShowRisk,
    this.riskBand,
    this.bookedForName,
    this.idempotencyKey,
    this.enabledReminderChannels,
    this.notify = const [],
  });

  final String patientId;
  final String staffId;
  final DateTime start;
  final DateTime end;
  final VisitType visitType;
  final String? departmentId;
  final String? reasonText;
  final String? referralRequestId;
  final double? noShowRisk;
  final RiskBand? riskBand;

  final String? bookedForName;

  final IdempotencyKey? idempotencyKey;

  final Set<ReminderChannel>? enabledReminderChannels;

  final List<NewNotification> notify;
}

abstract interface class AppointmentRepository {
  Future<Result<Appointment>> byId(String id);

  Future<Result<bool>> hasCareRelationship({
    required String staffId,
    required String patientId,
  });

  Future<Result<List<Appointment>>> forPatient(
    String patientId, {
    bool upcomingOnly = false,
  });

  Future<Result<List<Appointment>>> forStaffOnDay(String staffId, DateTime day);

  Future<Result<List<Appointment>>> forStaffInRange(
    String staffId,
    DateTime from,
    DateTime to,
  );

  Future<Result<List<Appointment>>> inRange(DateTime from, DateTime to);

  Stream<List<Appointment>> watchForStaffOnDay(String staffId, DateTime day);

  Future<Result<List<SlotDemandStat>>> slotDemandStats({
    String? staffId,
    Duration lookback = const Duration(days: 365),
    int minSample = 5,
  });

  Future<Result<int>> markOverdueNoShows({
    Duration grace = const Duration(minutes: 30),
    DateTime? now,
  });

  Future<Result<List<OpenSlot>>> openSlots(String staffId, DateTime day);

  Future<Result<Map<String, StaffAvailabilitySummary>>> availabilitySummaries(
    List<String> staffIds, {
    int days = 14,
  });

  Future<Result<List<ScheduleTemplate>>> templatesFor(String staffId);

  Future<Result<List<Appointment>>> previewScheduleChange({
    required String staffId,
    required List<NewScheduleTemplate> templates,
  });

  Future<Result<List<ScheduleTemplate>>> setTemplates({
    required String staffId,
    required List<NewScheduleTemplate> templates,
  });

  Future<Result<AvailabilityException>> addAvailabilityException({
    required String staffId,
    required DateTime start,
    required DateTime end,
    String? reason,
  });

  Future<Result<List<AvailabilityException>>> availabilityExceptions(
    String staffId,
    DateTime from,
    DateTime to,
  );

  Future<Result<Appointment>> book(BookingRequest request);

  Future<Result<Appointment>> reschedule({
    required String id,
    required String patientId,
    required DateTime newStart,
    required DateTime newEnd,
    Set<ReminderChannel>? enabledChannels,
    int? expectedVersion,
  });

  Future<Result<Appointment>> deskEdit({
    required String id,
    required String staffId,
    required DateTime start,
    required DateTime end,
    required VisitType visitType,
    String? reasonText,
    int? expectedVersion,
  });

  Future<Result<void>> cancel(
    String id, {
    required String patientId,
    int? expectedVersion,
  });

  Future<Result<void>> updateStatus({
    required String id,
    required String staffId,
    required AppointmentStatus status,
    int? expectedVersion,
  });

  Future<Result<void>> updateRiskBand({
    required String id,
    required String staffId,
    required RiskBand riskBand,
    Set<ReminderChannel>? enabledChannels,
    int? expectedVersion,
  });

  Future<Result<void>> deskCheckIn(
    String id, {
    required DateTime at,
    int? expectedVersion,
  });

  Future<Result<void>> markCheckedIn(
    String id, {
    required String staffId,
    required DateTime at,
    int? expectedVersion,
  });

  Future<Result<void>> markCalledIn(
    String id, {
    required String staffId,
    required DateTime at,
    int? expectedVersion,
    List<NewNotification> notify = const [],
  });

  Future<Result<void>> markArrived(
    String id, {
    required String staffId,
    required DateTime at,
    int? expectedVersion,
  });

  Future<Result<void>> completeVisit({
    required String id,
    required String staffId,
    String? outcomeNote,
    int? expectedVersion,
  });

  Future<Result<Appointment>> openWalkInVisit({
    required String patientId,
    required String staffId,
    required String departmentId,
    required String ticketTag,
    String? reasonText,
  });

  Future<Result<Appointment>> transfer({
    required String id,
    required String fromStaffId,
    required String toStaffId,
    int? expectedVersion,
  });
}
