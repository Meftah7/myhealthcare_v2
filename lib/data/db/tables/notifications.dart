library;

import 'package:drift/drift.dart';

import '../../../domain/enums.dart';
import 'users.dart';

@DataClassName('NotificationRow')
class Notifications extends Table {
  TextColumn get id => text()();
  TextColumn get recipientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();

  TextColumn get category => textEnum<NotificationCategory>()();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get body => text()();

  TextColumn get deepLink => text().nullable()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  DateTimeColumn get readAt => dateTime().nullable()();

  TextColumn get sourceEventId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
