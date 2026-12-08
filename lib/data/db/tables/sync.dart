library;

import 'package:drift/drift.dart';

@DataClassName('IdempotencyRecordRow')
class IdempotencyRecords extends Table {
  TextColumn get key => text()();

  TextColumn get scope => text()();

  TextColumn get actorAccountId => text().nullable()();

  TextColumn get resultRef => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

enum OutboxStatus { pending, delivered, failed }

@DataClassName('OutboxEventRow')
class OutboxEvents extends Table {
  TextColumn get id => text()();

  TextColumn get type => text()();

  TextColumn get payload => text()();
  TextColumn get status =>
      textEnum<OutboxStatus>().withDefault(const Constant('pending'))();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get nextAttemptAt => dateTime()();
  DateTimeColumn get deliveredAt => dateTime().nullable()();

  TextColumn get lastError => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
