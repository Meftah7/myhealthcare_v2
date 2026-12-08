library;

import 'package:drift/drift.dart';

import '../../../domain/enums.dart';
import 'appointments.dart';
import 'users.dart';

@DataClassName('PaymentMethodRow')
class PaymentMethods extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get brand => text()();
  TextColumn get last4 => text().withLength(min: 4, max: 4)();
  IntColumn get expiryMonth => integer()();
  IntColumn get expiryYear => integer()();
  TextColumn get holderName => text()();
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('InvoiceRow')
class Invoices extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();

  TextColumn get appointmentId => text().nullable().references(
    Appointments,
    #id,
    onDelete: KeyAction.setNull,
  )();

  RealColumn get subtotal => real().withDefault(const Constant(0))();

  RealColumn get taxRate => real().withDefault(const Constant(10))();
  RealColumn get taxAmount => real().withDefault(const Constant(0))();
  RealColumn get totalAmount => real().withDefault(const Constant(0))();

  TextColumn get status =>
      textEnum<InvoiceStatus>().withDefault(const Constant('pending'))();

  DateTimeColumn get issuedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get dueDate => dateTime().nullable()();
  DateTimeColumn get paidAt => dateTime().nullable()();

  TextColumn get paymentMethod => text().nullable()();
  TextColumn get notes => text().nullable()();

  TextColumn get paidByAccountId => text().nullable()();

  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('WalletTransactionRow')
class WalletTransactions extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();
  TextColumn get type => textEnum<WalletTransactionType>()();

  RealColumn get amount => real()();

  TextColumn get method => text().nullable()();

  TextColumn get invoiceId => text().nullable().references(
    Invoices,
    #id,
    onDelete: KeyAction.setNull,
  )();

  TextColumn get actorAccountId => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('PaymentTransactionRow')
class PaymentTransactions extends Table {
  TextColumn get id => text()();
  TextColumn get patientId =>
      text().references(Users, #id, onDelete: KeyAction.cascade)();

  TextColumn get invoiceId => text().nullable().references(
    Invoices,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get kind => textEnum<PaymentKind>()();
  TextColumn get method => textEnum<PaymentMethodKind>()();
  TextColumn get status =>
      textEnum<PaymentStatus>().withDefault(const Constant('initiated'))();

  RealColumn get amount => real()();

  TextColumn get provider => text()();

  TextColumn get requestReference => text().unique()();

  TextColumn get providerReference => text().nullable()();

  TextColumn get methodDescriptor => text().nullable()();

  TextColumn get refundOfId => text().nullable()();

  TextColumn get reason => text().nullable()();

  TextColumn get failureReason => text().nullable()();
  TextColumn get actorAccountId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get settledAt => dateTime().nullable()();

  DateTimeColumn get reconciledAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('SimulatedGatewayChargeRow')
class SimulatedGatewayCharges extends Table {
  TextColumn get reference => text()();
  TextColumn get providerReference => text()();

  TextColumn get operation => text()();

  TextColumn get status => text()();
  IntColumn get amountFils => integer()();
  TextColumn get declineCode => text().nullable()();

  TextColumn get parentProviderReference => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {reference};
}
