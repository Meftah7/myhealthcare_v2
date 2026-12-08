library;

import 'package:drift/drift.dart';

import '../../../domain/enums.dart';
import 'users.dart';

@DataClassName('ScheduleTemplateRow')
class ScheduleTemplates extends Table {
  TextColumn get id => text()();
  TextColumn get staffId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();

  IntColumn get weekday => integer()();

  IntColumn get startMinutes => integer()();
  IntColumn get endMinutes => integer()();
  IntColumn get slotMinutes => integer().withDefault(const Constant(20))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('AvailabilityExceptionRow')
class AvailabilityExceptions extends Table {
  TextColumn get id => text()();
  TextColumn get staffId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get startsAt => dateTime()();
  DateTimeColumn get endsAt => dateTime()();
  TextColumn get reason => text().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('AppointmentRow')
class Appointments extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get staffId => text().references(Users, #id)();
  TextColumn get departmentId =>
      text().nullable().references(Departments, #id)();

  DateTimeColumn get slotStart => dateTime()();
  DateTimeColumn get slotEnd => dateTime()();
  TextColumn get visitType => textEnum<VisitType>()();
  TextColumn get status =>
      textEnum<AppointmentStatus>().withDefault(const Constant('booked'))();
  TextColumn get reasonText => text().nullable()();
  DateTimeColumn get bookedAt => dateTime().withDefault(currentDateAndTime)();

  RealColumn get noShowRisk => real().nullable()();
  TextColumn get riskBand => textEnum<RiskBand>().nullable()();

  IntColumn get remindersSent => integer().withDefault(const Constant(0))();

  DateTimeColumn get calledInAt => dateTime().nullable()();

  DateTimeColumn get checkedInAt => dateTime().nullable()();

  TextColumn get outcomeNote => text().nullable()();

  DateTimeColumn get completedAt => dateTime().nullable()();

  TextColumn get ticketTag => text().nullable()();

  TextColumn get roomNumber => text().nullable()();

  TextColumn get bookedForName => text().nullable()();

  TextColumn get bookedByAccountId => text().nullable()();

  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('ReminderRow')
class Reminders extends Table {
  TextColumn get id => text()();
  TextColumn get appointmentId =>
      text().references(Appointments, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get scheduledFor => dateTime()();
  TextColumn get channel => textEnum<ReminderChannel>()();
  TextColumn get kind =>
      textEnum<ReminderKind>().withDefault(const Constant('standard'))();
  TextColumn get deliveryStatus => textEnum<ReminderDeliveryStatus>()
      .withDefault(const Constant('queued'))();
  IntColumn get deliveryAttempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();

  DateTimeColumn get nextAttemptAt => dateTime().nullable()();
  DateTimeColumn get sentAt => dateTime().nullable()();
  BoolColumn get acknowledged => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
