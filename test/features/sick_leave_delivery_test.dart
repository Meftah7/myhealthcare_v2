// Sick leave end to end, as the people who use it: a doctor requests it from
// the patient's chart, an administrator confirms it, and the patient — signing
// in afterwards on the same running app — finds the certificate in their
// documents and a notification telling them it is ready.

import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/domain/enums.dart';
import 'package:myhealthcare/features/admin/application/admin_providers.dart';
import 'package:myhealthcare/features/care/presentation/issued_documents_screen.dart';
import 'package:myhealthcare/features/patient_chart/application/chart_providers.dart';

import '../support/sessions.dart';

String _email(String id, String prefix) =>
    '$prefix${int.parse(id.substring('${prefix}_'.length))}@myhealth.demo';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'an approved sick leave reaches the patient with a notification',
    () async {
      final (c, db) = await seededContainer();

      // A real care relationship: a seeded visit between a doctor and patient.
      final visit = await (db.select(db.appointments)..limit(1)).getSingle();
      final patientId = visit.patientId;

      await signInAs(c, _email(visit.staffId, 'staff'));
      final requested = await c
          .read(chartActionsProvider(patientId))
          .issueSickLeave(
            diagnosis: 'Influenza',
            fromDate: DateTime(2026, 12, 2),
            toDate: DateTime(2026, 12, 4),
          );
      expect(requested.isOk, isTrue, reason: '${requested.failureOrNull}');
      final id = requested.valueOrNull!.id;

      await signInAs(c, 'admin@myhealth.demo');
      final pending = await c.read(pendingSickLeaveRequestsProvider.future);
      expect(pending.map((r) => r.id), contains(id));
      final approved = await c.read(adminSickLeaveActionsProvider).approve(id);
      expect(approved.isOk, isTrue, reason: '${approved.failureOrNull}');

      await signInAs(c, _email(patientId, 'patient'));

      final docs = await c.read(
        patientLegacyDocumentsProvider(patientId).future,
      );
      expect(
        docs.sickLeave.map((s) => (s.id, s.status)),
        contains((id, SickLeaveStatus.approved)),
      );

      final inbox =
          (await c.read(notificationRepositoryProvider).forRecipient(patientId))
              .valueOrNull!;
      expect(inbox.map((n) => n.title), contains('Your sick leave is ready'));
    },
  );
}
