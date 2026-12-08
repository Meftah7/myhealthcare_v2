import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/core/di.dart';
import 'package:myhealthcare/core/failures.dart';
import 'package:myhealthcare/data/db/app_database.dart';
import 'package:myhealthcare/data/repositories/appointment_repository_impl.dart';
import 'package:myhealthcare/data/repositories/family_link_repository_impl.dart';
import 'package:myhealthcare/data/seed/seeder.dart';
import 'package:myhealthcare/domain/entities/appointment.dart';
import 'package:myhealthcare/domain/enums.dart';
import 'package:myhealthcare/features/auth/application/session.dart';
import 'package:myhealthcare/features/booking/application/booking_providers.dart';
import 'package:myhealthcare/features/patient/application/family_link_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'request must accept before an active link exists, and rejects duplicates',
    () async {
      final db = newTestDatabase();
      addTearDown(db.close);
      await Seeder(db).run();
      final repo = FamilyLinkRepositoryImpl(db);

      final patients = (await db.select(db.users).get())
          .where((u) => u.role == UserRole.patient)
          .toList();
      final a = patients[0].id;
      final b = patients[1].id;

      final self = await repo.request(
        ownerPatientId: a,
        viewerPatientId: a,
        permission: FamilyLinkPermission.viewOnly,
      );
      expect(self.isErr, isTrue);

      final requested = await repo.request(
        ownerPatientId: b,
        viewerPatientId: a,
        permission: FamilyLinkPermission.viewOnly,
      );
      expect(requested.isOk, isTrue);
      expect(requested.valueOrNull!.status, FamilyLinkStatus.pending);

      final beforeAccept = await repo.activeLink(
        viewerPatientId: a,
        ownerPatientId: b,
      );
      expect(beforeAccept.valueOrNull, isNull);

      final dup = await repo.request(
        ownerPatientId: b,
        viewerPatientId: a,
        permission: FamilyLinkPermission.manage,
      );
      expect(dup.isErr, isTrue);
      expect(dup.failureOrNull!.message, contains('already pending'));

      final wrongAcceptor = await repo.accept(
        linkId: requested.valueOrNull!.id,
        actingPatientId: a,
      );
      expect(wrongAcceptor.isErr, isTrue);

      final accepted = await repo.accept(
        linkId: requested.valueOrNull!.id,
        actingPatientId: b,
      );
      expect(accepted.isOk, isTrue);
      expect(accepted.valueOrNull!.status, FamilyLinkStatus.accepted);

      final afterAccept = await repo.activeLink(
        viewerPatientId: a,
        ownerPatientId: b,
      );
      expect(afterAccept.valueOrNull, isNotNull);
      expect(
        afterAccept.valueOrNull!.permission,
        FamilyLinkPermission.viewOnly,
      );
    },
  );

  test(
    'either side can decline a pending request or unlink an accepted one',
    () async {
      final db = newTestDatabase();
      addTearDown(db.close);
      await Seeder(db).run();
      final repo = FamilyLinkRepositoryImpl(db);

      final patients = (await db.select(db.users).get())
          .where((u) => u.role == UserRole.patient)
          .toList();
      final a = patients[0].id;
      final b = patients[1].id;
      final c = patients[2].id;

      final r1 = await repo.request(
        ownerPatientId: b,
        viewerPatientId: a,
        permission: FamilyLinkPermission.viewOnly,
      );
      final cancelled = await repo.decline(
        linkId: r1.valueOrNull!.id,
        actingPatientId: a,
      );
      expect(cancelled.isOk, isTrue);

      final r2 = await repo.request(
        ownerPatientId: b,
        viewerPatientId: a,
        permission: FamilyLinkPermission.viewOnly,
      );
      final stranger = await repo.decline(
        linkId: r2.valueOrNull!.id,
        actingPatientId: c,
      );
      expect(stranger.isErr, isTrue);

      await repo.accept(linkId: r2.valueOrNull!.id, actingPatientId: b);
      final unlinked = await repo.unlink(
        linkId: r2.valueOrNull!.id,
        actingPatientId: b,
      );
      expect(unlinked.isOk, isTrue);
      final gone = await repo.activeLink(viewerPatientId: a, ownerPatientId: b);
      expect(gone.valueOrNull, isNull);
    },
  );

  test(
    'manage permission lets a linked patient cancel; view-only cannot',
    () async {
      final db = newTestDatabase();
      addTearDown(db.close);
      await Seeder(db).run();

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
        ],
      );
      addTearDown(container.dispose);

      final familyRepo = FamilyLinkRepositoryImpl(db);
      final apptRepo = AppointmentRepositoryImpl(db);
      final patients = (await db.select(db.users).get())
          .where((u) => u.role == UserRole.patient)
          .toList();
      final manager = patients[0];
      final viewer = patients[1];

      final owner = patients[2];
      final staffId = (await db.select(db.appointments).get()).first.staffId;
      final day = DateTime.now().add(const Duration(days: 3));
      for (final i in [0, 1]) {
        final start = DateTime(day.year, day.month, day.day, 10 + i);
        await db
            .into(db.appointments)
            .insert(
              AppointmentsCompanion.insert(
                id: 'family-link-cancel-$i',
                patientId: owner.id,
                staffId: staffId,
                slotStart: start,
                slotEnd: start.add(const Duration(minutes: 30)),
                visitType: VisitType.followUp,
                status: const Value(AppointmentStatus.booked),
              ),
            );
      }
      final ownerAppts = <Appointment>[
        for (final i in [0, 1])
          (await apptRepo.forPatient(
            owner.id,
          )).valueOrNull!.firstWhere((a) => a.id == 'family-link-cancel-$i'),
      ];

      final manageReq = await familyRepo.request(
        ownerPatientId: owner.id,
        viewerPatientId: manager.id,
        permission: FamilyLinkPermission.manage,
      );
      await familyRepo.accept(
        linkId: manageReq.valueOrNull!.id,
        actingPatientId: owner.id,
      );
      final viewReq = await familyRepo.request(
        ownerPatientId: owner.id,
        viewerPatientId: viewer.id,
        permission: FamilyLinkPermission.viewOnly,
      );
      await familyRepo.accept(
        linkId: viewReq.valueOrNull!.id,
        actingPatientId: owner.id,
      );

      await container
          .read(sessionProvider.notifier)
          .login(email: viewer.email, password: Seeder.demoPassword);
      final deniedResult = await container
          .read(familyLinkControllerProvider)
          .cancelForLinkedAccount(
            ownerPatientId: owner.id,
            appointmentId: ownerAppts[0].id,
          );
      expect(deniedResult.isErr, isTrue);
      expect(deniedResult.failureOrNull!.message, contains('view access'));
      final stillOpen = await apptRepo.forPatient(owner.id);
      expect(
        stillOpen.valueOrNull!
            .firstWhere((a) => a.id == ownerAppts[0].id)
            .status,
        isNot(AppointmentStatus.cancelled),
      );

      await container.read(sessionProvider.notifier).logout();
      await container
          .read(sessionProvider.notifier)
          .login(email: manager.email, password: Seeder.demoPassword);
      final allowedResult = await container
          .read(familyLinkControllerProvider)
          .cancelForLinkedAccount(
            ownerPatientId: owner.id,
            appointmentId: ownerAppts[1].id,
          );
      expect(
        allowedResult.isOk,
        isTrue,
        reason: allowedResult.failureOrNull?.message,
      );
      final updated = await apptRepo.forPatient(owner.id);
      expect(
        updated.valueOrNull!.firstWhere((a) => a.id == ownerAppts[1].id).status,
        AppointmentStatus.cancelled,
      );
    },
  );

  test(
    'manage permission lets a linked patient book for the owner; view-only cannot',
    () async {
      final db = newTestDatabase();
      addTearDown(db.close);
      await Seeder(db).run();

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
        ],
      );
      addTearDown(container.dispose);

      final familyRepo = FamilyLinkRepositoryImpl(db);
      final apptRepo = AppointmentRepositoryImpl(db);
      final patients = (await db.select(db.users).get())
          .where((u) => u.role == UserRole.patient)
          .toList();
      final manager = patients[3];
      final viewer = patients[4];
      final owner = patients[5];

      final manageReq = await familyRepo.request(
        ownerPatientId: owner.id,
        viewerPatientId: manager.id,
        permission: FamilyLinkPermission.manage,
      );
      await familyRepo.accept(
        linkId: manageReq.valueOrNull!.id,
        actingPatientId: owner.id,
      );
      final viewReq = await familyRepo.request(
        ownerPatientId: owner.id,
        viewerPatientId: viewer.id,
        permission: FamilyLinkPermission.viewOnly,
      );
      await familyRepo.accept(
        linkId: viewReq.valueOrNull!.id,
        actingPatientId: owner.id,
      );

      final depts = await container.read(departmentsProvider.future);
      final staff = await container.read(
        departmentStaffProvider(depts.first.id).future,
      );
      var date = DateTime.now().add(const Duration(days: 2));
      while (date.weekday == DateTime.friday ||
          date.weekday == DateTime.saturday) {
        date = date.add(const Duration(days: 1));
      }
      final draft = BookingRequestDraft(
        departmentId: depts.first.id,
        staffId: staff.first.id,
        date: DateTime(date.year, date.month, date.day),
      );

      final beforeCount = (await apptRepo.forPatient(
        owner.id,
      )).valueOrNull!.length;

      await container
          .read(sessionProvider.notifier)
          .login(email: viewer.email, password: Seeder.demoPassword);
      container.read(bookingDraftProvider.notifier).state = draft;
      container.read(bookingTargetPatientIdProvider.notifier).state = owner.id;
      await expectLater(
        container.read(rankedSlotsProvider.future),
        throwsA(
          isA<AuthFailure>().having(
            (failure) => failure.message,
            'message',
            contains('manage access'),
          ),
        ),
      );
      expect(
        (await apptRepo.forPatient(owner.id)).valueOrNull!.length,
        beforeCount,
      );

      await container.read(sessionProvider.notifier).logout();
      await container
          .read(sessionProvider.notifier)
          .login(email: manager.email, password: Seeder.demoPassword);
      expect(container.read(bookingTargetPatientIdProvider), isNull);
      container.read(bookingDraftProvider.notifier).state = draft;
      container.read(bookingTargetPatientIdProvider.notifier).state = owner.id;
      final managerRanked = await container.read(rankedSlotsProvider.future);
      expect(managerRanked, isNotEmpty);
      final allowedBooking = await container
          .read(bookingControllerProvider)
          .confirm(managerRanked.first);
      expect(allowedBooking.isOk, isTrue);
      expect(allowedBooking.valueOrNull!.patientId, owner.id);
      expect(
        (await apptRepo.forPatient(owner.id)).valueOrNull!.length,
        beforeCount + 1,
      );
    },
  );
}
