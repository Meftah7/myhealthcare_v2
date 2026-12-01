// Reception books a nurse → the nurse sends the case back → reception books
// the right doctor.

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/db/app_database.dart';
import 'package:myhealthcare/domain/enums.dart';
import 'package:myhealthcare/domain/nurse_request.dart';
import 'package:myhealthcare/domain/repositories/appointment_repository.dart';
import 'package:myhealthcare/features/auth/application/session.dart';
import 'package:myhealthcare/features/workforce/workforce_repository.dart';
import 'package:myhealthcare/features/workspace/workspace_repository.dart';

import '../support/sessions.dart';

void main() {
  test('a nurse visit ends at reception, who book the doctor', () async {
    final (c, db) = await seededContainer();
    // The demo staff accounts and their shifts.
    await c.read(appBootstrapProvider.future);
    await signInAs(c, 'reception@myhealth.demo');
    final appointments = c.read(appointmentRepositoryProvider);
    var day = DateTime.now().add(const Duration(days: 7));
    while (day.weekday == DateTime.friday || day.weekday == DateTime.saturday) {
      day = day.add(const Duration(days: 1));
    }
    final slots = (await appointments.openSlots(
      'staff_nurse',
      day,
    )).valueOrNull!;
    expect(slots, isNotEmpty);
    final patient =
        (await c.read(patientRepositoryProvider).search('')).valueOrNull!.first;
    final booked = await appointments.book(
      BookingRequest(
        patientId: patient.id,
        staffId: 'staff_nurse',
        start: slots.first.start,
        end: slots.first.end,
        visitType: VisitType.newPatient,
      ),
    );
    expect(booked.failureOrNull, isNull);
    final visit = booked.valueOrNull!.id;
    // The patient arrives today.
    final now = DateTime.now();
    await (db.update(db.appointments)..where((a) => a.id.equals(visit))).write(
      AppointmentsCompanion(
        slotStart: Value(now),
        slotEnd: Value(now.add(const Duration(minutes: 20))),
        // What the desk's check-in stores.
        status: const Value(AppointmentStatus.confirmed),
        checkedInAt: Value(now),
        // Its ticket number belongs to the day it was booked for.
        ticketTag: const Value(null),
      ),
    );

    await signInAs(c, 'nurse@myhealth.demo');
    final nurse = c.read(workforceRepositoryProvider);
    // The patient waiting now is listed first.
    final intake = ((await nurse.read('intakes'))['rows'] as List)
        .cast<WorkspaceData>()
        .first;
    expect(intake['appointment_id'], visit);
    expect(intake['nurse_visit'], 1);
    final department = (await c.read(departmentRepositoryProvider).all())
        .valueOrNull!
        .first
        .name;
    await nurse.saveIntake(
      intake: intake,
      note: '',
      requestKey: 'k1',
      temperature: 37.9,
      toReception: (department: department, message: 'Fever for two days'),
    );

    await signInAs(c, 'reception@myhealth.demo');
    final desk = c.read(workforceRepositoryProvider);
    Future<List<WorkspaceData>> waiting() async =>
        ((await desk.read('nurseReferrals'))['rows'] as List)
            .cast<WorkspaceData>();
    final row = (await waiting()).single;
    expect(row['id'], visit);
    final referral = parseNurseReferral(row['outcome_note'] as String)!;
    expect(referral.department, department);
    expect(referral.message, 'Fever for two days');
    await desk.markNurseReferralBooked(visit);
    expect(await waiting(), isEmpty);

    // Patients still can't book a nurse themselves.
    await signInAs(c, 'patient1@myhealth.demo');
    final own = c.read(currentUserProvider)!.id;
    final refused = await appointments.book(
      BookingRequest(
        patientId: own,
        staffId: 'staff_nurse',
        start: slots.last.start,
        end: slots.last.end,
        visitType: VisitType.followUp,
      ),
    );
    expect(refused.isOk, isFalse);
  });
}
