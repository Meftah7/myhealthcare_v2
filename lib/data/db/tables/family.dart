library;

import 'package:drift/drift.dart';

import '../../../domain/enums.dart';
import 'users.dart';

@DataClassName('FamilyLinkRow')
class FamilyLinks extends Table {
  TextColumn get id => text()();

  TextColumn get ownerPatientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();

  TextColumn get viewerPatientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get permission => textEnum<FamilyLinkPermission>()();
  TextColumn get status =>
      textEnum<FamilyLinkStatus>().withDefault(const Constant('pending'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get respondedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
