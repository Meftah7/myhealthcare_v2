library;

import 'package:drift/drift.dart';

import '../../../domain/enums.dart';
import 'users.dart';

@DataClassName('AiSummaryRow')
class AiSummaries extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get generatedAt =>
      dateTime().withDefault(currentDateAndTime)();

  TextColumn get modelId => text()();
  TextColumn get promptVersion => text()();

  TextColumn get summaryMarkdown => text()();

  TextColumn get keyEventsJson => text().withDefault(const Constant('[]'))();
  TextColumn get trendsJson => text().withDefault(const Constant('[]'))();
  TextColumn get redFlagsJson => text().withDefault(const Constant('[]'))();

  TextColumn get inputHash => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('StaffTaskRow')
class StaffTasks extends Table {
  TextColumn get id => text()();
  TextColumn get staffId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get patientId => text().nullable().references(Users, #id)();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get kind => textEnum<TaskKind>()();
  DateTimeColumn get dueAt => dateTime().nullable()();
  TextColumn get priority =>
      textEnum<WorkPriority>().withDefault(const Constant('routine'))();
  TextColumn get coverageStaffId =>
      text().nullable().references(Users, #id, onDelete: KeyAction.setNull)();
  DateTimeColumn get escalatedAt => dateTime().nullable()();

  DateTimeColumn get nextReviewAt => dateTime().nullable()();
  TextColumn get status =>
      textEnum<TaskStatus>().withDefault(const Constant('open'))();

  RealColumn get ruleScore => real().withDefault(const Constant(0))();

  RealColumn get aiPriorityScore => real().nullable()();
  TextColumn get aiRationale => text().nullable()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('RiskFlagRow')
class RiskFlags extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get kind => textEnum<RiskFlagKind>()();
  TextColumn get severity => textEnum<Severity>()();
  TextColumn get rationale => text()();
  DateTimeColumn get detectedAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get source =>
      textEnum<FlagSource>().withDefault(const Constant('rule'))();

  TextColumn get dedupeKey => text()();

  TextColumn get acknowledgedBy => text().nullable().references(Users, #id)();
  DateTimeColumn get acknowledgedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class RiskSourceAliases extends Table {
  TextColumn get sourceKey => text()();
  TextColumn get canonicalKey => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column<Object>> get primaryKey => {sourceKey};
}
