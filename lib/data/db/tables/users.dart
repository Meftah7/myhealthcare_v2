library;

import 'package:drift/drift.dart';

import '../../../domain/enums.dart';
import '../converters.dart';

@DataClassName('DepartmentRow')
class Departments extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get description => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('UserRow')
class Users extends Table {
  TextColumn get id => text()();
  TextColumn get role => textEnum<UserRole>()();
  TextColumn get fullName => text().withLength(min: 1, max: 160)();
  TextColumn get email => text().withLength(min: 3, max: 254).unique()();
  TextColumn get passwordHash => text()();
  TextColumn get passwordSalt => text()();
  TextColumn get phone => text().nullable()();
  DateTimeColumn get dob => dateTime().nullable()();
  TextColumn get gender => textEnum<Gender>().nullable()();
  TextColumn get nationalId => text().nullable()();

  TextColumn get avatarPath => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  IntColumn get failedLoginAttempts =>
      integer().withDefault(const Constant(0))();

  DateTimeColumn get lockedUntil => dateTime().nullable()();

  BoolColumn get hasLogin => boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('PasswordResetRequestRow')
class PasswordResetRequests extends Table {
  TextColumn get id => text()();
  TextColumn get userId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();

  TextColumn get identifierEntered => text()();
  DateTimeColumn get requestedAt =>
      dateTime().withDefault(currentDateAndTime)();
  BoolColumn get resolved => boolean().withDefault(const Constant(false))();
  TextColumn get resolvedByStaffId =>
      text().nullable().references(Users, #id)();
  DateTimeColumn get resolvedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('PatientProfileRow')
class PatientProfiles extends Table {
  TextColumn get userId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get bloodType => text().nullable()();
  TextColumn get allergies => text()
      .map(const StringListConverter())
      .withDefault(const Constant('[]'))();
  TextColumn get chronicConditions => text()
      .map(const StringListConverter())
      .withDefault(const Constant('[]'))();
  TextColumn get emergencyContact => text().nullable()();

  TextColumn get familyMembers => text()
      .map(const FamilyMemberListConverter())
      .withDefault(const Constant('[]'))();

  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {userId};
}

@DataClassName('StaffProfileRow')
class StaffProfiles extends Table {
  TextColumn get userId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get specialty => text().nullable()();
  TextColumn get departmentId =>
      text().nullable().references(Departments, #id)();
  TextColumn get licenseNo => text().nullable()();
  TextColumn get jobTitle => text().nullable()();

  TextColumn get presence => textEnum<PresenceStatus>().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {userId};
}
