// Doctor → nurse → doctor, within one open visit.

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/data/db/app_database.dart';
import 'package:myhealthcare/domain/enums.dart';
import 'package:myhealthcare/domain/nurse_request.dart';
import 'package:myhealthcare/features/workforce/workforce_repository.dart';
import 'package:myhealthcare/features/workspace/workspace_repository.dart';

import '../support/sessions.dart';

void main() {
  test('the doctor cannot end the visit until the nurse sends the patient '
      'back', () async {
    final (c, db) = await seededContainer();
    // An open visit of staff_01, today.
    final visit = (await db.select(db.appointments).get()).firstWhere(
      (a) => a.staffId == 'staff_01' && a.status == AppointmentStatus.booked,
    );
    final now = DateTime.now();
    await (db.update(
      db.appointments,
    )..where((a) => a.id.equals(visit.id))).write(
      AppointmentsCompanion(
        slotStart: Value(now),
        slotEnd: Value(now.add(const Duration(minutes: 20))),
        status: const Value(AppointmentStatus.inProgress),
        checkedInAt: Value(now),
        // Its ticket number belongs to the day it was booked for.
        ticketTag: const Value(null),
      ),
    );
    Future<List<WorkspaceData>> intakes() async => [
      for (final row
          in (await c.read(workforceRepositoryProvider).read('intakes'))['rows']
              as List)
        if ((row as Map)['appointment_id'] == visit.id) row.cast(),
    ];
    Future<bool> endVisit() async =>
        (await c
                .read(appointmentRepositoryProvider)
                .completeVisit(id: visit.id, staffId: 'staff_01'))
            .isOk;

    await signInAs(c, 'staff1@myhealth.demo');
    final repo = c.read(workforceRepositoryProvider);
    await repo.sendToNurse(visit.id, 'staff_nurse', 'Check blood pressure');
    await expectLater(
      repo.sendToNurse(visit.id, 'staff_nurse', 'Again'),
      throwsA(anything),
    );
    expect(await endVisit(), isFalse);
    // Nor by setting the status directly.
    final direct = await c
        .read(appointmentRepositoryProvider)
        .updateStatus(
          id: visit.id,
          staffId: 'staff_01',
          status: AppointmentStatus.completed,
        );
    expect(direct.isOk, isFalse);

    // Cancelling frees the visit; then send again.
    await repo.cancelNurseRequest((await intakes()).single['id'] as String);
    expect(await intakes(), isEmpty);
    await repo.sendToNurse(visit.id, 'staff_nurse', 'Check blood pressure');

    await signInAs(c, 'nurse@myhealth.demo');
    var row = (await intakes()).single;
    expect(
      splitIntakeNote(row['observation_note'] as String).request,
      'Check blood pressure',
    );
    await c
        .read(workforceRepositoryProvider)
        .saveIntake(
          intake: row,
          note: 'Slightly high',
          requestKey: 'k1',
          systolic: 142,
          diastolic: 91,
        );

    await signInAs(c, 'staff1@myhealth.demo');
    row = (await intakes()).single;
    expect(row['status'], 'completed');
    expect(row['systolic'], 142);
    expect(
      splitIntakeNote(row['observation_note'] as String).note,
      'Slightly high',
    );

    // A second round keeps the first note, and cancelling restores it.
    await c
        .read(workforceRepositoryProvider)
        .sendToNurse(visit.id, 'staff_nurse', 'Repeat it');
    expect(await endVisit(), isFalse);
    await c
        .read(workforceRepositoryProvider)
        .cancelNurseRequest(row['id'] as String);
    row = (await intakes()).single;
    expect(row['status'], 'completed');
    expect(
      splitIntakeNote(row['observation_note'] as String).note,
      'Slightly high',
    );
    expect(await endVisit(), isTrue);
  });
}
