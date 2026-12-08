library;

import 'package:drift/drift.dart';

import '../../../domain/enums.dart';
import 'appointments.dart';
import 'users.dart';

@DataClassName('SickLeaveRow')
class SickLeaveCertificates extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get issuedByStaffId => text().references(Users, #id)();

  TextColumn get appointmentId => text().nullable().references(
    Appointments,
    #id,
    onDelete: KeyAction.setNull,
  )();

  TextColumn get diagnosis => text().withLength(min: 1, max: 300)();
  DateTimeColumn get fromDate => dateTime()();
  DateTimeColumn get toDate => dateTime()();
  TextColumn get notes => text().nullable()();

  DateTimeColumn get issuedAt => dateTime().withDefault(currentDateAndTime)();

  TextColumn get status =>
      textEnum<SickLeaveStatus>().withDefault(const Constant('approved'))();
  TextColumn get reviewedBy => text().nullable().references(Users, #id)();
  DateTimeColumn get reviewedAt => dateTime().nullable()();

  TextColumn get decisionNote => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('CareMessageRow')
class CareMessages extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get staffId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();

  BoolColumn get fromStaff => boolean()();
  TextColumn get body => text().withLength(min: 1, max: 4000)();
  DateTimeColumn get sentAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get readAt => dateTime().nullable()();

  TextColumn get senderAccountId => text().nullable()();
  TextColumn get queueOwnerStaffId =>
      text().nullable().references(Users, #id, onDelete: KeyAction.setNull)();
  TextColumn get coverageStaffId =>
      text().nullable().references(Users, #id, onDelete: KeyAction.setNull)();
  DateTimeColumn get responseDueAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('WalkInRow')
class WalkInTickets extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get departmentId => text().references(Departments, #id)();

  TextColumn get ticketTag => text()();

  TextColumn get status =>
      textEnum<WalkInStatus>().withDefault(const Constant('waiting'))();
  TextColumn get reason => text().nullable()();

  TextColumn get sourceAppointmentId => text().nullable().references(
    Appointments,
    #id,
    onDelete: KeyAction.setNull,
  )();

  TextColumn get createdByStaffId => text().references(Users, #id)();

  TextColumn get claimedByStaffId =>
      text().nullable().references(Users, #id, onDelete: KeyAction.setNull)();

  TextColumn get resultAppointmentId => text().nullable().references(
    Appointments,
    #id,
    onDelete: KeyAction.setNull,
  )();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get resolvedAt => dateTime().nullable()();

  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('ReferralRequestRow')
class ReferralRequests extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get appointmentId => text().nullable().references(
    Appointments,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get requestedByStaffId => text().references(Users, #id)();
  TextColumn get reason => text().withLength(min: 1, max: 2000)();

  TextColumn get status => textEnum<ReferralRequestStatus>().withDefault(
    const Constant('pending'),
  )();

  TextColumn get decidedByAdminId =>
      text().nullable().references(Users, #id, onDelete: KeyAction.setNull)();
  TextColumn get decisionNote => text().nullable()();
  DateTimeColumn get decidedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get ownerStaffId =>
      text().nullable().references(Users, #id, onDelete: KeyAction.setNull)();
  TextColumn get coverageStaffId =>
      text().nullable().references(Users, #id, onDelete: KeyAction.setNull)();
  DateTimeColumn get dueAt => dateTime().nullable()();
  TextColumn get priority =>
      textEnum<WorkPriority>().withDefault(const Constant('routine'))();
  TextColumn get handoverNote => text().nullable()();
  TextColumn get receivingDepartmentId => text().nullable().references(
    Departments,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get linkedAppointmentId => text().nullable().references(
    Appointments,
    #id,
    onDelete: KeyAction.setNull,
  )();

  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('HomeVisitRow')
class HomeVisitRequests extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get addressText => text().withLength(min: 1, max: 500)();
  DateTimeColumn get preferredDate => dateTime()();
  TextColumn get reasonText => text().withLength(min: 1, max: 1000)();

  TextColumn get status =>
      textEnum<HomeVisitStatus>().withDefault(const Constant('requested'))();

  TextColumn get departmentId => text().nullable().references(
    Departments,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get assignedStaffId =>
      text().nullable().references(Users, #id, onDelete: KeyAction.setNull)();

  TextColumn get decisionNote => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get decidedAt => dateTime().nullable()();

  TextColumn get requestedByAccountId => text().nullable()();

  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
