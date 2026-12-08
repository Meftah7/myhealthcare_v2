library;

import 'package:drift/drift.dart';

import '../../../domain/enums.dart';
import 'appointments.dart';
import 'document_workflow.dart';
import 'users.dart';

@DataClassName('MedicalRecordRow')
class MedicalRecords extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();

  TextColumn get authorStaffId => text().nullable().references(Users, #id)();

  TextColumn get appointmentId => text().nullable().references(
    Appointments,
    #id,
    onDelete: KeyAction.setNull,
  )();

  TextColumn get recordType => textEnum<RecordType>()();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get body => text().nullable()();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get sourceFacility => text().nullable()();

  TextColumn get referralUrgency => textEnum<ReferralUrgency>().nullable()();

  TextColumn get attachmentPath => text().nullable()();

  TextColumn get extractedText => text().nullable()();

  BoolColumn get uploadedByPatient =>
      boolean().withDefault(const Constant(false))();

  TextColumn get createdByAccountId => text().nullable()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  TextColumn get reviewStatus => textEnum<ImportReviewStatus>().withDefault(
    const Constant('notRequired'),
  )();
  TextColumn get reviewedByStaffId =>
      text().nullable().references(Users, #id)();
  DateTimeColumn get reviewedAt => dateTime().nullable()();
  TextColumn get reviewNote => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('DocumentFileRow')
class DocumentFiles extends Table {
  TextColumn get id => text()();
  TextColumn get recordId => text().unique().references(
    MedicalRecords,
    #id,
    onDelete: KeyAction.cascade,
  )();
  TextColumn get fileName => text()();
  TextColumn get mimeType => text()();
  IntColumn get sizeBytes => integer()();

  TextColumn get sha256 => text()();
  BlobColumn get bytes => blob()();
  DateTimeColumn get storedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('RecordReadRow')
class RecordReads extends Table {
  TextColumn get recordId =>
      text().references(MedicalRecords, #id, onDelete: KeyAction.cascade)();
  TextColumn get accountId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get readAt => dateTime()();
  @override
  Set<Column<Object>> get primaryKey => {recordId, accountId};
}

@DataClassName('RecordCorrectionRow')
class RecordCorrections extends Table {
  TextColumn get id => text()();
  TextColumn get recordId =>
      text().references(MedicalRecords, #id, onDelete: KeyAction.cascade)();
  TextColumn get patientId => text().references(Users, #id)();
  TextColumn get requestedByAccountId => text().references(Users, #id)();
  TextColumn get reason => text().withLength(min: 1, max: 2000)();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('LabValueRow')
class LabValues extends Table {
  TextColumn get id => text()();
  TextColumn get recordId =>
      text().references(MedicalRecords, #id, onDelete: KeyAction.cascade)();
  TextColumn get analyte => text()();
  RealColumn get value => real()();
  TextColumn get unit => text().nullable()();
  RealColumn get refLow => real().nullable()();
  RealColumn get refHigh => real().nullable()();
  TextColumn get abnormalFlag =>
      textEnum<AbnormalFlag>().withDefault(const Constant('normal'))();
  TextColumn get source => text().nullable()();
  TextColumn get provenance => text().nullable()();
  TextColumn get verificationStatus => textEnum<VerificationStatus>()
      .withDefault(const Constant('unverified'))();
  TextColumn get verifiedByStaffId =>
      text().nullable().references(Users, #id, onDelete: KeyAction.setNull)();
  DateTimeColumn get verifiedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('ResultReviewRow')
class ResultReviews extends Table {
  TextColumn get id => text()();
  TextColumn get recordId =>
      text().references(MedicalRecords, #id, onDelete: KeyAction.cascade)();
  TextColumn get ownerStaffId =>
      text().nullable().references(Users, #id, onDelete: KeyAction.setNull)();
  TextColumn get coverageStaffId =>
      text().nullable().references(Users, #id, onDelete: KeyAction.setNull)();
  DateTimeColumn get dueAt => dateTime()();
  TextColumn get priority =>
      textEnum<WorkPriority>().withDefault(const Constant('routine'))();
  TextColumn get status => textEnum<ResultReviewStatus>().withDefault(
    const Constant('unassigned'),
  )();
  TextColumn get escalationNote => text().nullable()();
  DateTimeColumn get resolvedAt => dateTime().nullable()();
  TextColumn get resolvedByStaffId =>
      text().nullable().references(Users, #id, onDelete: KeyAction.setNull)();
  TextColumn get resolutionNote => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('VitalsRow')
class Vitals extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get recordedAt => dateTime()();
  TextColumn get appointmentId => text().nullable().references(
    Appointments,
    #id,
    onDelete: KeyAction.setNull,
  )();

  IntColumn get systolic => integer().nullable()();
  IntColumn get diastolic => integer().nullable()();
  IntColumn get heartRate => integer().nullable()();
  RealColumn get tempC => real().nullable()();
  RealColumn get weightKg => real().nullable()();
  RealColumn get heightCm => real().nullable()();
  IntColumn get spo2 => integer().nullable()();
  RealColumn get glucose => real().nullable()();

  TextColumn get recordedByStaffId =>
      text().nullable().references(Users, #id)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('MedicationRow')
class Medications extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get prescriberId => text().nullable().references(Users, #id)();

  DateTimeColumn get issuedAt => dateTime().nullable()();
  IntColumn get orderedUnits => integer().nullable()();

  TextColumn get appointmentId => text().nullable().references(
    Appointments,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  TextColumn get dose => text().nullable()();
  TextColumn get frequency => text().nullable()();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('MedicationDispenseRow')
class MedicationDispenses extends Table {
  TextColumn get id => text()();
  TextColumn get medicationId =>
      text().references(Medications, #id, onDelete: KeyAction.cascade)();
  TextColumn get patientId => text().references(Users, #id)();
  TextColumn get pharmacistId => text().references(Users, #id)();
  TextColumn get outcome => textEnum<DispenseOutcome>()();
  TextColumn get quantity => text().nullable()();
  TextColumn get batch => text().nullable()();
  DateTimeColumn get expiry => dateTime().nullable()();
  TextColumn get note => text().nullable()();
  TextColumn get idempotencyKey => text().unique()();
  DateTimeColumn get recordedAt => dateTime()();

  TextColumn get stockBatchId => text().nullable()();
  IntColumn get units => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('StockBatchRow')
class PharmacyStockBatches extends Table {
  TextColumn get id => text()();
  TextColumn get itemName => text().withLength(min: 1, max: 200)();
  TextColumn get batch => text().withLength(min: 1, max: 80)();
  DateTimeColumn get expiry => dateTime()();
  IntColumn get quantity => integer()();
  TextColumn get unit => text().withDefault(const Constant('units'))();
  TextColumn get receivedBy => text().references(Users, #id)();
  DateTimeColumn get receivedAt => dateTime()();
  TextColumn get idempotencyKey => text().unique()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('DentalChartEntryRow')
class DentalChartEntries extends Table {
  TextColumn get id => text()();
  TextColumn get patientId => text().references(Users, #id)();
  TextColumn get appointmentId => text().references(Appointments, #id)();
  IntColumn get tooth => integer()();
  TextColumn get kind => textEnum<DentalEntryKind>()();
  TextColumn get surface => text().nullable()();
  TextColumn get note => text().withLength(min: 1, max: 1000)();

  TextColumn get fulfilsId => text().nullable()();
  TextColumn get authorId => text().references(Users, #id)();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get idempotencyKey => text().unique()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('EncounterDraftRow')
class EncounterDrafts extends Table {
  TextColumn get appointmentId =>
      text().references(Appointments, #id, onDelete: KeyAction.cascade)();
  TextColumn get patientId => text().references(Users, #id)();
  TextColumn get authorStaffId => text().references(Users, #id)();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get medicationsJson => text().withDefault(const Constant('[]'))();
  BoolColumn get referralRequested =>
      boolean().withDefault(const Constant(false))();
  IntColumn get version => integer().withDefault(const Constant(1))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {appointmentId};
}

@DataClassName('SignedNoteRow')
class SignedNotes extends Table {
  TextColumn get id => text()();
  TextColumn get appointmentId =>
      text().unique().references(Appointments, #id)();
  TextColumn get patientId => text().references(Users, #id)();
  TextColumn get authorStaffId => text().references(Users, #id)();
  TextColumn get body => text()();
  DateTimeColumn get signedAt => dateTime().withDefault(currentDateAndTime)();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('SignedNoteAmendmentRow')
class SignedNoteAmendments extends Table {
  TextColumn get id => text()();
  TextColumn get signedNoteId =>
      text().references(SignedNotes, #id, onDelete: KeyAction.cascade)();
  TextColumn get authorStaffId => text().references(Users, #id)();
  TextColumn get body => text()();
  DateTimeColumn get amendedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('DocumentVerificationRow')
class DocumentVerifications extends Table {
  TextColumn get code => text()();

  TextColumn get documentType => text()();
  TextColumn get entityId => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();

  TextColumn get issuer => text()();

  TextColumn get summary => text()();
  DateTimeColumn get issuedAt => dateTime()();
  TextColumn get issuedVersionId =>
      text().nullable().references(IssuedDocumentVersions, #id)();

  TextColumn get validity => text().withDefault(const Constant('legacy'))();
  DateTimeColumn get revokedAt => dateTime().nullable()();
  TextColumn get revokedBy => text().nullable().references(Users, #id)();
  TextColumn get revocationReason => text().nullable()();

  @override
  Set<Column> get primaryKey => {code};

  @override
  List<Set<Column>> get uniqueKeys => [
    {documentType, entityId},
  ];
}
