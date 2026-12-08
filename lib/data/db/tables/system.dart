library;

import 'package:drift/drift.dart';

import '../../../domain/enums.dart';
import 'users.dart';

@DataClassName('AdminWorkRow')
class AdminWorkItems extends Table {
  TextColumn get id => text()();
  TextColumn get sourceType => text()();
  TextColumn get sourceId => text()();
  TextColumn get ownerId => text().nullable().references(Users, #id)();
  DateTimeColumn get dueAt => dateTime().nullable()();
  TextColumn get status => text().withDefault(const Constant('open'))();
  TextColumn get outcome => text().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  DateTimeColumn get updatedAt => dateTime()();
  @override
  Set<Column<Object>> get primaryKey => {id};
  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {sourceType, sourceId},
  ];
}

@DataClassName('AdminWorkHistoryRow')
class AdminWorkHistory extends Table {
  TextColumn get id => text()();
  TextColumn get workId => text().references(AdminWorkItems, #id)();
  TextColumn get actorId => text().references(Users, #id)();
  TextColumn get beforeJson => text()();
  TextColumn get afterJson => text()();
  TextColumn get reason => text()();
  DateTimeColumn get at => dateTime()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('ClinicConfigurationRow')
class ClinicConfigurations extends Table {
  TextColumn get id => text()();
  TextColumn get valueJson => text()();
  DateTimeColumn get updatedAt => dateTime()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('AuditLogRow')
class AuditLog extends Table {
  TextColumn get id => text()();
  TextColumn get actorUserId => text().nullable().references(Users, #id)();
  TextColumn get action => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text().nullable()();
  TextColumn get detail => text().nullable()();

  TextColumn get subjectPatientId => text().nullable()();
  DateTimeColumn get at => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('AppSettingsRow')
class AppSettings extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  BoolColumn get aiEnabled => boolean().withDefault(const Constant(true))();

  BoolColumn get mockMode => boolean().withDefault(const Constant(true))();
  TextColumn get modelId =>
      text().withDefault(const Constant('gemini-2.0-flash'))();

  RealColumn get aiTaskWeight => real().withDefault(const Constant(0.5))();

  IntColumn get seedVersion => integer().withDefault(const Constant(0))();

  TextColumn get clinicOpenDays => text().nullable()();
  IntColumn get clinicOpenHour => integer().nullable()();
  IntColumn get clinicCloseHour => integer().nullable()();

  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('FeedbackRow')
class Feedbacks extends Table {
  TextColumn get id => text()();
  TextColumn get reporterId => text().nullable().references(Users, #id)();
  TextColumn get category => textEnum<FeedbackCategory>()();
  TextColumn get message => text()();
  TextColumn get status =>
      textEnum<FeedbackStatus>().withDefault(const Constant('open'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get handledByAdminId => text().nullable().references(Users, #id)();
  DateTimeColumn get handledAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('AiUsageRow')
class AiUsageLog extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text().nullable().references(Users, #id)();
  TextColumn get feature => textEnum<AiFeature>()();
  BoolColumn get usedLiveModel =>
      boolean().withDefault(const Constant(false))();
  TextColumn get summary => text().nullable()();
  DateTimeColumn get at => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
