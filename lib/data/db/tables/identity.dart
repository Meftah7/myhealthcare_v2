library;

import 'package:drift/drift.dart';

import '../../../domain/identity/identity.dart';
import 'users.dart';

@DataClassName('AccountRecoveryTokenRow')
class AccountRecoveryTokens extends Table {
  TextColumn get id => text()();
  TextColumn get userId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get codeHash => text()();
  TextColumn get codeSalt => text()();

  TextColumn get sentTo => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get expiresAt => dateTime()();
  IntColumn get failedAttempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get consumedAt => dateTime().nullable()();
  DateTimeColumn get invalidatedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('CareTeamAssignmentRow')
class CareTeamAssignments extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get staffId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get role => textEnum<CareTeamRole>()();
  DateTimeColumn get assignedAt => dateTime()();
  TextColumn get assignedBy => text().nullable()();
  DateTimeColumn get endedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('StaffCredentialRow')
class StaffCredentials extends Table {
  TextColumn get id => text()();
  TextColumn get staffId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get kind => textEnum<CredentialKind>()();
  TextColumn get identifier => text()();
  TextColumn get issuer => text().nullable()();
  DateTimeColumn get recordedAt => dateTime()();
  DateTimeColumn get validUntil => dateTime().nullable()();
  DateTimeColumn get verifiedAt => dateTime().nullable()();
  DateTimeColumn get revokedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
