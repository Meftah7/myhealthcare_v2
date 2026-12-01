// Front desk "Edit appointment": clinician, time, visit type and reason.

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/db/app_database.dart';
import 'package:myhealthcare/domain/entities/entities.dart';
import 'package:myhealthcare/domain/enums.dart';
import 'package:myhealthcare/domain/repositories/appointment_repository.dart';

import '../support/sessions.dart';

void main() {
  test('the desk changes the doctor, time, type and reason', () async {
    final (c, db) = await seededContainer();
    addTearDown(c.dispose);
    await signInAs(c, 'reception@myhealth.demo');
    final repo = c.read(appointmentRepositoryProvider);
    final today = await repo.openSlots('staff_01', _soon());
    final first = today.valueOrNull!.first;
    final patient =
        (await c.read(patientRepositoryProvider).search('')).valueOrNull!.first;
    final booked = (await repo.book(
      BookingRequest(
        patientId: patient.id,
        staffId: 'staff_01',
        start: first.start,
        end: first.end,
        visitType: VisitType.followUp,
      ),
    )).valueOrNull!;

    // Only the type and reason: the time and queue number stay.
    final retyped = (await repo.deskEdit(
      id: booked.id,
      staffId: booked.staffId,
      start: booked.slotStart,
      end: booked.slotEnd,
      visitType: VisitType.urgentCare,
      reasonText: '  Tooth pain  ',
    )).valueOrNull!;
    expect(retyped.visitType, VisitType.urgentCare);
    expect(retyped.reasonText, 'Tooth pain');
    expect(retyped.ticketTag, booked.ticketTag);

    // Another clinic's dentist at one of their open times.
    final dentist = (await c.read(userRepositoryProvider).allStaff())
        .valueOrNull!
        .firstWhere((s) => s.role == StaffRole.dentist);
    final slot = (await repo.openSlots(dentist.id, _soon())).valueOrNull!.last;
    final moved = await repo.deskEdit(
      id: booked.id,
      staffId: dentist.id,
      start: slot.start,
      end: slot.end,
      visitType: VisitType.urgentCare,
      reasonText: 'Tooth pain',
    );
    expect(moved.failureOrNull, isNull);
    expect(moved.valueOrNull!.staffId, dentist.id);
    expect(moved.valueOrNull!.departmentId, dentist.departmentId);
    expect(moved.valueOrNull!.slotStart, slot.start);

    // A checked-in patient moved within the day stays checked in; a move to
    // another day needs a new check-in.
    // (Checked in directly: the desk only checks in today's visits.)
    await (db.update(
      db.appointments,
    )..where((a) => a.id.equals(booked.id))).write(
      const AppointmentsCompanion(status: Value(AppointmentStatus.checkedIn)),
    );
    final times = (await repo.openSlots(dentist.id, _soon())).valueOrNull!;
    Future<Appointment> move(OpenSlot to) async => (await repo.deskEdit(
      id: booked.id,
      staffId: dentist.id,
      start: to.start,
      end: to.end,
      visitType: VisitType.urgentCare,
    )).valueOrNull!;
    expect((await move(times.first)).status, AppointmentStatus.checkedIn);
    final later = (await repo.openSlots(
      dentist.id,
      _soon().add(const Duration(days: 7)),
    )).valueOrNull!.first;
    expect((await move(later)).status, AppointmentStatus.booked);

    // A doctor's time can't be kept for someone who doesn't take bookings.
    final pharmacist = (await c.read(userRepositoryProvider).allStaff())
        .valueOrNull!
        .firstWhere((s) => s.role == StaffRole.pharmacist);
    final refused = await repo.deskEdit(
      id: booked.id,
      staffId: pharmacist.id,
      start: slot.start,
      end: slot.end,
      visitType: VisitType.urgentCare,
    );
    expect(refused.isOk, isFalse);

    // Only the desk may use it.
    await signInAs(c, 'staff1@myhealth.demo');
    final denied = await repo.deskEdit(
      id: booked.id,
      staffId: dentist.id,
      start: slot.start,
      end: slot.end,
      visitType: VisitType.followUp,
    );
    expect(denied.isOk, isFalse);
  });
}

/// A weekday about a week ahead, so there are open times.
DateTime _soon() {
  var day = DateTime.now().add(const Duration(days: 7));
  while (day.weekday == DateTime.friday || day.weekday == DateTime.saturday) {
    day = day.add(const Duration(days: 1));
  }
  return day;
}
