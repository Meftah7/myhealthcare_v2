/// Synthetic dataset generator (P1-20, P1-21).
///
/// Seeded RNG → byte-identical data on every run. The data is **correlated,
/// not random**: chronic patients attend more often, some patients genuinely
/// no-show a lot, and lab values drift toward each condition's abnormal side
/// over time. That correlation is what the no-show model (P4) learns and what
/// the rule engine (P5) reacts to.
library;

import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../../core/utils/format.dart';
import '../../core/utils/ticketing.dart';
import '../../domain/enums.dart';
import '../../services/auth/password_hasher.dart';
import '../db/app_database.dart';
import 'demo_workforce.dart';
import 'vocab/clinical.dart';
import 'vocab/names.dart';

class SeedResult {
  const SeedResult({
    required this.departments,
    required this.staff,
    required this.patients,
    required this.appointments,
    required this.records,
  });
  final int departments;
  final int staff;
  final int patients;
  final int appointments;
  final int records;
}

class Seeder {
  Seeder(this._db, {int seed = 20260101, this.seedingEnabled = kDebugMode})
    : _rng = Random(seed),
      _patternRng = Random(seed + 1),
      // Cheap work factor for the ~72 demo accounts — the hash string records
      // the count, so login (which reads it back) still verifies fine.
      _hasher = const PasswordHasher(iterations: 1000);

  final AppDatabase _db;
  final bool seedingEnabled;
  final Random _rng;
  final Random _patternRng;
  final PasswordHasher _hasher;

  /// Facility-wide ticket count per (day, hour) bucket — resets at midnight,
  /// matching `AppointmentRepositoryImpl._issueTicketTag`.
  final _ticketsPerBucket = <String, int>{};

  /// Bump when the generation logic changes so existing DBs re-seed.
  /// v4: clinic day extended to 08:00–20:00.
  /// v5: completed visits are billed, so Billing has invoices to show.
  /// v6: each patient gets a starter notification feed.
  /// v7: every appointment carries a ticket tag + room number.
  /// v8: each patient starts with one saved card in their wallet.
  /// v9: staff members get a starting presence status.
  /// v10: a starter feedback inbox for the admin dashboard.
  /// v15: consultation flow — a couple of pending referral requests and
  /// department walk-in tickets for the new admin / staff queues.
  /// v16: one demo account per remaining staff role (nurse, receptionist,
  /// pharmacist, dentist).
  /// v17: a Dental department and weekday schedule for the dentist.
  static const seedVersion = 17;

  /// Password for every seeded account (documented in the README).
  static const demoPassword = 'password';

  static final _epoch = DateTime(2026, 8, 31);
  static final _historyStart = DateTime(2024, 8, 31);

  /// Demo bookings dated after [_epoch] were still to come when the data was
  /// generated. As real time passes them, nobody is there to run them and every
  /// one reads as a no-show, so they are given ordinary outcomes. Only the
  /// seeder's own bookings are touched, and none a person has acted on (called
  /// in, arrived, cancelled or marked absent).
  Future<void> settlePastDemoBookings({DateTime? now}) async {
    if (!seedingEnabled) {
      throw StateError('Demo seeding is disabled in production mode.');
    }
    final cutoff = (now ?? DateTime.now()).subtract(const Duration(days: 1));
    final automatic = {
      for (final entry in await (_db.select(
        _db.auditLog,
      )..where((a) => a.action.equals('appointment.auto_no_show'))).get())
        entry.entityId,
    };
    final overdue =
        await (_db.select(_db.appointments)..where(
              (a) =>
                  a.id.like('appt_patient_%') &
                  a.slotStart.isBiggerThanValue(_epoch) &
                  a.slotStart.isSmallerThanValue(cutoff) &
                  a.checkedInAt.isNull() &
                  a.calledInAt.isNull() &
                  a.status.isInValues(const [
                    AppointmentStatus.booked,
                    AppointmentStatus.confirmed,
                    AppointmentStatus.noShow,
                  ]),
            ))
            .get();
    if (overdue.isEmpty) return;
    // One batch, so starting the app stays quick.
    await _db.batch((batch) {
      for (final row in overdue) {
        if (row.status == AppointmentStatus.noShow &&
            !automatic.contains(row.id)) {
          continue;
        }
        // Fixed by the booking's id, so every run reaches the same outcome.
        final bucket = row.id.codeUnits.fold(
          0,
          (sum, unit) => (sum * 31 + unit) % 1000003,
        );
        final outcome = switch (bucket % 100) {
          < 84 => AppointmentStatus.completed,
          < 94 => AppointmentStatus.noShow,
          _ => AppointmentStatus.cancelled,
        };
        final attended = outcome == AppointmentStatus.completed;
        final called = row.slotStart.add(Duration(minutes: 5 + bucket % 21));
        batch.update(
          _db.appointments,
          AppointmentsCompanion(
            status: Value(outcome),
            calledInAt: Value(attended ? called : null),
            checkedInAt: Value(attended ? called : null),
            completedAt: Value(attended ? row.slotEnd : null),
          ),
          where: (a) => a.id.equals(row.id),
        );
      }
    });
  }

  /// Keeps the demo's figures alive: past bookings get outcomes, and the
  /// nurse, pharmacist and dentist have recent work. Called on every start,
  /// including the first.
  Future<void> addDemoActivity({DateTime? now}) async {
    await settlePastDemoBookings(now: now);
    await DemoWorkforce(
      _db,
      demoEnabled: seedingEnabled,
    ).recentActivity(now: now);
  }

  /// Runs the seeder unless the DB is already at [seedVersion] (or [force]).
  Future<SeedResult?> run({bool force = false}) async {
    if (!seedingEnabled) {
      throw StateError('Demo seeding is disabled in production mode.');
    }
    final current = await _currentSeedVersion();
    final existing = await _db.select(_db.users).get();
    if (!force && (current != 0 || existing.isNotEmpty)) {
      await _db.transaction(() async {
        await DemoWorkforce(_db, demoEnabled: seedingEnabled).repair();
        if (current < seedVersion) await _setSeedVersion(seedVersion);
      });
      return null;
    }
    return _db.transaction(() async {
      if (force) await _wipe();
      final result = await _generate();
      await _db.installProposedDocumentPolicies();
      await _setSeedVersion(seedVersion);
      return result;
    });
  }

  /// P1-21: wipe all demo data and regenerate from scratch.
  Future<SeedResult> reset() async {
    if (!seedingEnabled) {
      throw StateError('Demo reset is disabled in production mode.');
    }
    return _db.transaction(() async {
      await _wipe();
      final result = await _generate();
      await _db.installProposedDocumentPolicies();
      await _setSeedVersion(seedVersion);
      return result;
    });
  }

  // --- generation --------------------------------------------------------

  Future<SeedResult> _generate() async {
    _ticketsPerBucket.clear();
    await _seedAdmin();
    final deptIds = await _seedDepartments();
    final staff = await _seedStaff(deptIds);
    final patients = await _seedPatients();

    var appts = 0;
    var records = 0;
    for (final p in patients) {
      final counts = await _seedPatientHistory(p, staff);
      appts += counts.$1;
      records += counts.$2;
    }

    await _seedFeedback(patients, staff);
    await _seedCareServices(patients, staff);
    // Recent abnormal results are open, owned review work (Phase 4).
    await _db.backfillResultReviews(
      recentSince: _epoch.subtract(const Duration(days: 14)),
    );
    // One account per remaining staff role, seeded last so the deterministic
    // patient/doctor data above is unchanged.
    await DemoWorkforce(_db, demoEnabled: seedingEnabled).repair();

    return SeedResult(
      departments: (await _db.select(_db.departments).get()).length,
      staff: (await (_db.select(
        _db.users,
      )..where((u) => u.role.equalsValue(UserRole.staff))).get()).length,
      patients: patients.length,
      appointments: appts,
      records: records,
    );
  }

  Future<void> _seedAdmin() => _insertUser(
    id: 'admin_01',
    role: UserRole.admin,
    fullName: 'System Administrator',
    email: 'admin@myhealth.demo',
    male: true,
    dob: _epoch.subtract(const Duration(days: 365 * 40)),
  );

  Future<List<String>> _seedDepartments() async {
    final ids = <String>[];
    for (var i = 0; i < departments.length; i++) {
      final d = departments[i];
      final id = 'dept_${i + 1}';
      await _db
          .into(_db.departments)
          .insert(
            DepartmentsCompanion.insert(
              id: id,
              name: d.name,
              description: Value(d.description),
            ),
          );
      ids.add(id);
    }
    return ids;
  }

  Future<List<_Staff>> _seedStaff(List<String> deptIds) async {
    final staff = <_Staff>[];
    var n = 0;
    for (var d = 0; d < departments.length; d++) {
      final dept = departments[d];
      // ~2–3 staff per department → 12 total.
      final perDept = d < 2 ? 3 : 2;
      for (var i = 0; i < perDept; i++) {
        n++;
        final id = 'staff_${n.toString().padLeft(2, '0')}';
        final male = _rng.nextBool();
        final name = _fullName(male: male);
        await _insertUser(
          id: id,
          role: UserRole.staff,
          fullName: name, // honorific added at display time (clinicianName)
          email: 'staff$n@myhealth.demo',
          male: male,
          dob: _epoch.subtract(Duration(days: 365 * (32 + _rng.nextInt(25)))),
        );
        await _db
            .into(_db.staffProfiles)
            .insert(
              StaffProfilesCompanion.insert(
                userId: id,
                specialty: Value(dept.specialties[i % dept.specialties.length]),
                departmentId: Value(deptIds[d]),
                licenseNo: Value('BH-${10000 + n}'),
                jobTitle: const Value('Consultant'),
                // Most on duty; a couple mid-consultation or on a break so the
                // dashboard + directory show a realistic mix.
                presence: Value(switch (n % 5) {
                  0 => PresenceStatus.inConsultation,
                  3 => PresenceStatus.onBreak,
                  _ => PresenceStatus.onDuty,
                }),
              ),
            );
        // A weekday schedule: Sun–Thu, 08:00–20:00, 20-minute slots.
        for (final weekday in const [7, 1, 2, 3, 4]) {
          await _db
              .into(_db.scheduleTemplates)
              .insert(
                ScheduleTemplatesCompanion.insert(
                  id: '${id}_wd$weekday',
                  staffId: id,
                  weekday: weekday,
                  startMinutes: 8 * 60,
                  endMinutes: 20 * 60,
                ),
              );
        }
        staff.add(
          _Staff(id, deptIds[d], '${departmentLetterFor(dept.name)}-${i + 1}'),
        );
      }
    }
    return staff;
  }

  Future<List<_Patient>> _seedPatients() async {
    final patients = <_Patient>[];
    for (var i = 1; i <= 60; i++) {
      final id = 'patient_${i.toString().padLeft(3, '0')}';
      final male = _rng.nextBool();
      final age = 8 + _rng.nextInt(75);
      final dob = _epoch.subtract(
        Duration(days: 365 * age + _rng.nextInt(365)),
      );

      // Older adults accumulate more chronic conditions.
      final conditionCount = age < 30
          ? _weighted([0.85, 0.13, 0.02])
          : age < 55
          ? _weighted([0.45, 0.35, 0.15, 0.05])
          : _weighted([0.15, 0.30, 0.30, 0.20, 0.05]);
      final conditions = _sample(chronicConditions, conditionCount);

      // Hidden no-show tendency: most low, a stubborn ~quarter high.
      // Mirrors tools/ml/generate_dataset.py so the model trained offline
      // works on this app's data.
      final noShowTendency = _rng.nextDouble() < 0.24
          ? 0.45 + _rng.nextDouble() * 0.40
          : 0.02 + _rng.nextDouble() * 0.09;

      await _insertUser(
        id: id,
        role: UserRole.patient,
        fullName: _fullName(male: male),
        email: 'patient$i@myhealth.demo',
        male: male,
        dob: dob,
        nationalId: '${_rng.nextInt(3) + 8}${_digits(8)}',
      );
      await _db
          .into(_db.patientProfiles)
          .insert(
            PatientProfilesCompanion.insert(
              userId: id,
              bloodType: Value(_pick(_bloodTypes)),
              allergies: Value(
                _rng.nextDouble() < 0.25 ? [_pick(_allergens)] : const [],
              ),
              chronicConditions: Value(conditions.map((c) => c.name).toList()),
              emergencyContact: Value('+973 3${_digits(7)}'),
            ),
          );

      patients.add(
        _Patient(
          id: id,
          age: age,
          conditions: conditions,
          noShowTendency: noShowTendency,
        ),
      );
    }
    return patients;
  }

  /// Returns (appointmentCount, recordCount).
  Future<(int, int)> _seedPatientHistory(_Patient p, List<_Staff> staff) async {
    final chronic = p.conditions.isNotEmpty;
    // Chronic patients come in every 3–8 weeks; others a few times a year.
    final intervalDays = chronic
        ? 24 + _rng.nextInt(34)
        : 75 + _rng.nextInt(120);

    var appts = 0;
    var records = 0;
    var when = _historyStart.add(Duration(days: _rng.nextInt(intervalDays)));

    // Start each chronic condition on a medication near the first visit.
    for (final c in p.conditions) {
      final meds = medicationsByCondition[c.name];
      if (meds == null) continue;
      await _db
          .into(_db.medications)
          .insert(
            MedicationsCompanion.insert(
              id: 'med_${p.id}_${c.name.hashCode.toUnsigned(16)}',
              patientId: p.id,
              name: _pick(meds),
              startDate: when,
              prescriberId: Value(_pick(staff).id),
              dose: const Value('as directed'),
              frequency: const Value('once daily'),
              isActive: Value(_rng.nextDouble() < 0.9),
            ),
          );
    }

    while (when.isBefore(_epoch.add(const Duration(days: 90)))) {
      final doc = _pick(staff);
      final isFuture = when.isAfter(_epoch);
      final leadDays = isFuture ? when.difference(_epoch).inDays : 0;

      final status = _appointmentStatus(
        p,
        isFuture: isFuture,
        leadDays: leadDays,
      );
      final risk = _noShowProbability(p, leadDays: isFuture ? leadDays : 7);

      final hour = _pick(_demoHours);
      final slotStart = DateTime(
        when.year,
        when.month,
        when.day,
        hour, // 08:00–19:xx, within the 08:00–20:00 day
        _pick(const [0, 20, 40]),
      );
      final apptId = 'appt_${p.id}_${appts.toString().padLeft(2, '0')}';
      // Every appointment — past, present and future — gets a ticket tag and
      // a room, assigned the same way the live booking flow does.
      final bucket =
          '${slotStart.year}-${slotStart.month}-${slotStart.day}-${slotStart.hour}';
      final ticketNo = _ticketsPerBucket.update(
        bucket,
        (n) => n + 1,
        ifAbsent: () => 1,
      );
      await _db
          .into(_db.appointments)
          .insert(
            AppointmentsCompanion.insert(
              id: apptId,
              patientId: p.id,
              staffId: doc.id,
              slotStart: slotStart,
              slotEnd: slotStart.add(const Duration(minutes: 20)),
              visitType: chronic
                  ? VisitType.chronicCareReview
                  : _pick(VisitType.values),
              status: Value(status),
              departmentId: Value(doc.departmentId),
              reasonText: Value(_pick(visitReasons)),
              bookedAt: Value(
                when.subtract(Duration(days: 3 + _rng.nextInt(20))),
              ),
              noShowRisk: Value(risk),
              riskBand: Value(_band(risk)),
              remindersSent: Value(isFuture ? 0 : 1 + _rng.nextInt(2)),
              ticketTag: Value('${hourLetterFor(slotStart)}-$ticketNo'),
              // When a past visit was called in — the waiting time the
              // booking suggestions learn from.
              calledInAt: Value(
                !isFuture && status == AppointmentStatus.completed
                    ? slotStart.add(Duration(minutes: _demoWait(hour)))
                    : null,
              ),
              roomNumber: Value(doc.roomNumber),
            ),
          );
      appts++;

      // A completed visit leaves a note; chronic reviews add labs + vitals.
      if (status == AppointmentStatus.completed) {
        records += await _seedVisitRecords(p, doc, slotStart, apptId);
        await _seedInvoice(p, apptId, slotStart);
      }

      when = when.add(Duration(days: intervalDays + _rng.nextInt(21) - 10));
    }

    // A couple of recent risk flags for patients trending abnormal.
    if (chronic && _rng.nextDouble() < 0.4) {
      final c = _pick(p.conditions);
      await _db
          .into(_db.riskFlags)
          .insert(
            RiskFlagsCompanion.insert(
              id: 'flag_${p.id}_1',
              patientId: p.id,
              kind: RiskFlagKind.abnormalLab,
              severity: _rng.nextBool() ? Severity.warning : Severity.urgent,
              rationale: '${c.name}: recent results above target range.',
              dedupeKey: 'lab:${p.id}:${c.name}',
              detectedAt: Value(
                _epoch.subtract(Duration(days: _rng.nextInt(20))),
              ),
            ),
          );
    }

    await _seedNotifications(p);
    await _seedWallet(p);

    return (appts, records);
  }

  /// One saved card per patient, matching the ····4242 shown in their paid
  /// invoice history.
  Future<void> _seedWallet(_Patient p) async {
    // Derived from the patient id (not the shared RNG) so adding this step
    // doesn't shift every later random draw.
    final h = p.id.hashCode.toUnsigned(16);
    await _db
        .into(_db.paymentMethods)
        .insert(
          PaymentMethodsCompanion.insert(
            id: 'card_${p.id}',
            patientId: p.id,
            brand: 'Visa',
            last4: '4242',
            expiryMonth: 1 + (h % 12),
            expiryYear: 2028 + (h % 3),
            holderName: 'Card holder',
            isDefault: const Value(true),
          ),
        );
  }

  /// A starter feedback inbox so the admin "Feedback" view isn't empty —
  /// a handful of reports from real seeded patients and staff.
  Future<void> _seedFeedback(
    List<_Patient> patients,
    List<_Staff> staff,
  ) async {
    final samples = <(String, FeedbackCategory, String, FeedbackStatus)>[
      (
        patients[2].id,
        FeedbackCategory.featureRequest,
        'Could the appointment reminders be sent the evening before as well? '
            'A same-day nudge is easy to miss.',
        FeedbackStatus.open,
      ),
      (
        patients[7].id,
        FeedbackCategory.bug,
        'The vitals chart briefly shows last month twice after I add a new '
            'reading, until I pull to refresh.',
        FeedbackStatus.open,
      ),
      (
        staff[0].id,
        FeedbackCategory.generalFeedback,
        'The AI Scribe saves a lot of time on routine follow-ups — the '
            'structured plan field is spot on.',
        FeedbackStatus.resolved,
      ),
      (
        patients[13].id,
        FeedbackCategory.complaint,
        'I was charged tax on a cancelled visit and had to email to get it '
            'reversed.',
        FeedbackStatus.resolved,
      ),
      (
        patients[21].id,
        FeedbackCategory.featureRequest,
        'Please add a way to download an invoice as a PDF for insurance.',
        FeedbackStatus.open,
      ),
    ];
    var i = 0;
    for (final (reporterId, category, message, status) in samples) {
      final daysAgo = 2 + i * 4;
      await _db
          .into(_db.feedbacks)
          .insert(
            FeedbacksCompanion.insert(
              id: 'fbk_${i.toString().padLeft(2, '0')}',
              category: category,
              message: message,
              reporterId: Value(reporterId),
              status: Value(status),
              createdAt: Value(
                _epoch.subtract(Duration(days: daysAgo, hours: i * 3)),
              ),
              handledByAdminId: status == FeedbackStatus.resolved
                  ? const Value('admin_01')
                  : const Value.absent(),
              handledAt: status == FeedbackStatus.resolved
                  ? Value(_epoch.subtract(Duration(days: daysAgo - 1)))
                  : const Value.absent(),
            ),
          );
      i++;
    }
  }

  /// Batch B care services: a few doctor-issued sick notes, a couple of
  /// patient <-> doctor threads with a reply, and a small home-visit queue
  /// (P10-05, P10-07, P10-08).
  Future<void> _seedCareServices(
    List<_Patient> patients,
    List<_Staff> staff,
  ) async {
    // Sick leave — one for roughly every other patient, dated in the past.
    for (var i = 0; i < patients.length; i += 2) {
      final p = patients[i];
      final doc = _pick(staff);
      final from = _epoch.subtract(Duration(days: 20 + _rng.nextInt(90)));
      await _db
          .into(_db.sickLeaveCertificates)
          .insert(
            SickLeaveCertificatesCompanion.insert(
              id: 'sick_${p.id}',
              patientId: p.id,
              issuedByStaffId: doc.id,
              diagnosis: _pick(_sickReasons),
              fromDate: from,
              toDate: from.add(Duration(days: 1 + _rng.nextInt(4))),
              issuedAt: Value(from),
            ),
          );
    }

    // Messaging — a short thread for a handful of patients.
    for (var i = 0; i < patients.length && i < 5; i++) {
      final p = patients[i * 2 % patients.length];
      final doc = _pick(staff);
      final base = _epoch.subtract(Duration(days: 3 + i));
      await _db
          .into(_db.careMessages)
          .insert(
            CareMessagesCompanion.insert(
              id: 'msg_${p.id}_0',
              patientId: p.id,
              staffId: doc.id,
              fromStaff: false,
              body: _pick(_patientQuestions),
              sentAt: Value(base),
              readAt: Value(base.add(const Duration(hours: 2))),
            ),
          );
      await _db
          .into(_db.careMessages)
          .insert(
            CareMessagesCompanion.insert(
              id: 'msg_${p.id}_1',
              patientId: p.id,
              staffId: doc.id,
              fromStaff: true,
              body: _pick(_doctorReplies),
              sentAt: Value(base.add(const Duration(hours: 3))),
              // Left unread for the patient so the badge shows on first open.
            ),
          );
    }

    // Home visits — one waiting for triage, one already scheduled, one done.
    final hv = [
      (patients[1], HomeVisitStatus.requested, null),
      (
        patients[4],
        HomeVisitStatus.scheduled,
        'Nurse visit booked for Thu AM.',
      ),
      (
        patients[9],
        HomeVisitStatus.completed,
        'Visited and reviewed medications.',
      ),
    ];
    var k = 0;
    for (final (p, status, note) in hv) {
      await _db
          .into(_db.homeVisitRequests)
          .insert(
            HomeVisitRequestsCompanion.insert(
              id: 'hv_${p.id}',
              patientId: p.id,
              addressText:
                  'Building ${100 + k * 37}, Road ${20 + k}, '
                  'Block ${300 + k * 4}',
              preferredDate: _epoch.add(Duration(days: 2 + k * 3)),
              reasonText: _pick(_homeVisitReasons),
              status: Value(status),
              assignedStaffId: status == HomeVisitStatus.requested
                  ? const Value.absent()
                  : Value(_pick(staff).id),
              decisionNote: note == null ? const Value.absent() : Value(note),
              createdAt: Value(_epoch.subtract(Duration(days: 5 - k))),
              decidedAt: status == HomeVisitStatus.requested
                  ? const Value.absent()
                  : Value(_epoch.subtract(Duration(days: 4 - k))),
            ),
          );
      k++;
    }

    // A couple of pending doctor→admin referral requests for the admin queue.
    for (var i = 0; i < 2; i++) {
      final p = patients[3 + i * 5];
      await _db
          .into(_db.referralRequests)
          .insert(
            ReferralRequestsCompanion.insert(
              id: 'refreq_${p.id}',
              patientId: p.id,
              requestedByStaffId: _pick(staff).id,
              reason: i == 0
                  ? 'Persistent chest pain with exertional component — needs '
                        'cardiology assessment.'
                  : 'Abnormal renal function on repeat testing; requesting '
                        'nephrology input.',
              createdAt: Value(_epoch.subtract(Duration(days: 1 + i))),
            ),
          );
    }

    // Department walk-in tickets — one waiting, one already claimed & done.
    final cardiology = staff.firstWhere(
      (s) => s.roomNumber.startsWith('C'),
      orElse: () => staff.first,
    );
    final deptLetter = cardiology.roomNumber[0];
    for (var i = 0; i < 2; i++) {
      final p = patients[7 + i * 6];
      await _db
          .into(_db.walkInTickets)
          .insert(
            WalkInTicketsCompanion.insert(
              id: 'walkin_${p.id}',
              patientId: p.id,
              departmentId: cardiology.departmentId,
              ticketTag: '$deptLetter-${i + 1}',
              status: Value(i == 0 ? WalkInStatus.waiting : WalkInStatus.done),
              reason: Value(
                i == 0
                    ? 'Referred from Family Medicine for BP review'
                    : 'Referred for arrhythmia symptoms',
              ),
              createdByStaffId: 'admin_01',
              claimedByStaffId: i == 0
                  ? const Value.absent()
                  : Value(cardiology.id),
              createdAt: Value(_epoch.subtract(Duration(hours: 3 + i))),
              resolvedAt: i == 0
                  ? const Value.absent()
                  : Value(_epoch.subtract(const Duration(hours: 1))),
            ),
          );
    }
  }

  static const _sickReasons = [
    'Acute upper respiratory tract infection',
    'Acute gastroenteritis',
    'Migraine',
    'Post-procedure recovery',
    'Influenza-like illness',
    'Lower back strain',
  ];

  static const _patientQuestions = [
    'Is it okay to keep taking my blood pressure tablet with the new cough syrup?',
    'The rash from last visit is still there after a week — should I come in?',
    'Can I get a refill on my inhaler before my next appointment?',
    'My fasting sugar has been a bit high this week. Anything I should change?',
    'Do I need to fast before the blood test you ordered?',
  ];

  static const _doctorReplies = [
    'Yes, that combination is fine. Let me know if the cough is not better in a few days.',
    'Please book a short review so I can take a look — no need for an urgent slot.',
    "I've sent the refill to your pharmacy. Pick it up any time today.",
    "Keep logging the readings and cut back on evening carbs; we'll review at your visit.",
    'Yes — 8 hours fasting, water is fine.',
  ];

  static const _homeVisitReasons = [
    'Recently discharged and unable to travel to the clinic for a wound check.',
    'Elderly parent with limited mobility needs a medication review.',
    'Severe vertigo makes leaving the house unsafe right now.',
  ];

  /// A small starter feed for the Notifications centre, tied to the patient's
  /// real seeded data: a reminder for their next appointment, a nudge for any
  /// unpaid bill, a heads-up about their most recent lab record, and a system
  /// welcome. The most recent one or two stay unread.
  Future<void> _seedNotifications(_Patient p) async {
    final out = <NotificationsCompanion>[];
    var seq = 0;
    void add({
      required NotificationCategory category,
      required String title,
      required String body,
      required DateTime createdAt,
      String? deepLink,
    }) {
      out.add(
        NotificationsCompanion.insert(
          id: 'ntf_${p.id}_${seq++}',
          recipientId: p.id,
          category: category,
          title: title,
          body: body,
          createdAt: Value(createdAt),
          deepLink: Value(deepLink),
        ),
      );
    }

    add(
      category: NotificationCategory.system,
      title: 'Welcome to myhealth',
      body:
          'Your records, appointments, vitals and bills now live in one '
          'place. Tap any section to explore.',
      createdAt: _historyStart.add(const Duration(days: 1)),
    );

    final nextAppt =
        await (_db.select(_db.appointments)
              ..where(
                (a) =>
                    a.patientId.equals(p.id) &
                    a.slotStart.isBiggerThanValue(_epoch),
              )
              ..orderBy([(a) => OrderingTerm.asc(a.slotStart)])
              ..limit(1))
            .getSingleOrNull();
    if (nextAppt != null) {
      final place = [
        if (nextAppt.roomNumber != null) 'Room ${nextAppt.roomNumber}',
        if (nextAppt.ticketTag != null) 'ticket ${nextAppt.ticketTag}',
      ].join(', ');
      add(
        category: NotificationCategory.appointment,
        title: 'Upcoming appointment',
        body:
            'You have a visit on ${fmtDate(nextAppt.slotStart)} at '
            '${fmtTime(nextAppt.slotStart)}.'
            '${place.isEmpty ? '' : ' $place.'}',
        createdAt: _epoch.subtract(const Duration(hours: 20)),
        deepLink: '/patient/appointments',
      );
    }

    final unpaid =
        await (_db.select(_db.invoices)
              ..where(
                (i) =>
                    i.patientId.equals(p.id) &
                    i.status.equalsValue(InvoiceStatus.pending),
              )
              ..orderBy([(i) => OrderingTerm.asc(i.dueDate)])
              ..limit(1))
            .getSingleOrNull();
    if (unpaid != null) {
      final overdue =
          unpaid.dueDate != null && unpaid.dueDate!.isBefore(_epoch);
      add(
        category: NotificationCategory.billing,
        title: overdue ? 'Invoice overdue' : 'New invoice',
        body:
            'An invoice for BD ${unpaid.totalAmount.toStringAsFixed(2)} is '
            '${overdue ? 'past its due date' : 'awaiting payment'}. '
            'You can settle it in Billing.',
        createdAt: (unpaid.dueDate ?? unpaid.issuedAt).add(
          Duration(days: overdue ? 1 : -2),
        ),
        deepLink: '/patient/home/billing',
      );
    }

    final lab =
        await (_db.select(_db.medicalRecords)
              ..where(
                (r) =>
                    r.patientId.equals(p.id) &
                    r.recordType.equalsValue(RecordType.labResult),
              )
              ..orderBy([(r) => OrderingTerm.desc(r.occurredAt)])
              ..limit(1))
            .getSingleOrNull();
    if (lab != null) {
      add(
        category: NotificationCategory.labResult,
        title: 'Lab results ready',
        body:
            'Results from your ${fmtDate(lab.occurredAt)} visit are now in '
            'your health records.',
        createdAt: lab.occurredAt.add(const Duration(days: 1)),
        deepLink: '/patient/timeline',
      );
    }

    // Newest first; the two most recent stay unread, the rest are already read.
    out.sort((a, b) => b.createdAt.value.compareTo(a.createdAt.value));
    for (final (i, n) in out.indexed) {
      await _db
          .into(_db.notifications)
          .insert(
            n.copyWith(
              readAt: i < 2
                  ? const Value.absent()
                  : Value(n.createdAt.value.add(const Duration(hours: 6))),
            ),
          );
    }
  }

  /// Bills a completed visit. Most are already settled; the two most recent
  /// stay open (the older of them past its due date) so Billing always has
  /// something to pay and an overdue state to show.
  Future<void> _seedInvoice(_Patient p, String apptId, DateTime visitAt) async {
    const taxRate = 10.0;
    final subtotal = (15 + _rng.nextInt(46)) * 2.5; // BD 37.50 – BD 150.00
    final taxAmount = subtotal * (taxRate / 100);
    final issuedAt = visitAt.add(const Duration(hours: 2));
    final dueDate = issuedAt.add(const Duration(days: 14));

    final daysAgo = _epoch.difference(visitAt).inDays;
    final settled = daysAgo > 45;

    await _db
        .into(_db.invoices)
        .insert(
          InvoicesCompanion.insert(
            id: 'inv_${p.id}_${visitAt.millisecondsSinceEpoch}',
            patientId: p.id,
            appointmentId: Value(apptId),
            subtotal: Value(subtotal),
            taxRate: const Value(taxRate),
            taxAmount: Value(taxAmount),
            totalAmount: Value(subtotal + taxAmount),
            status: Value(settled ? InvoiceStatus.paid : InvoiceStatus.pending),
            issuedAt: Value(issuedAt),
            dueDate: Value(dueDate),
            paidAt: Value(
              settled ? issuedAt.add(const Duration(days: 3)) : null,
            ),
            paymentMethod: Value(settled ? 'Card ····4242' : null),
            notes: Value(_pick(_invoiceNotes)),
          ),
        );
    if (!settled) return;
    // A paid invoice always has the settled payment behind it (Phase 5).
    final paidAt = issuedAt.add(const Duration(days: 3));
    final invoiceId = 'inv_${p.id}_${visitAt.millisecondsSinceEpoch}';
    await _db
        .into(_db.paymentTransactions)
        .insert(
          PaymentTransactionsCompanion.insert(
            id: 'ptx_seed_$invoiceId',
            patientId: p.id,
            invoiceId: Value(invoiceId),
            kind: PaymentKind.invoiceCharge,
            method: PaymentMethodKind.card,
            status: const Value(PaymentStatus.settled),
            amount: subtotal + taxAmount,
            provider: 'simulated-card',
            requestReference: 'seed_$invoiceId',
            providerReference: Value('sim_ch_seed_$invoiceId'),
            methodDescriptor: const Value('Card ····4242'),
            createdAt: paidAt,
            updatedAt: paidAt,
            settledAt: Value(paidAt),
          ),
        );
    // …and the simulated provider's record of it, so it can be refunded.
    await _db
        .into(_db.simulatedGatewayCharges)
        .insert(
          SimulatedGatewayChargesCompanion.insert(
            reference: 'seed_$invoiceId',
            providerReference: 'sim_ch_seed_$invoiceId',
            operation: 'charge',
            status: 'captured',
            amountFils: ((subtotal + taxAmount) * 1000).round(),
            createdAt: paidAt,
          ),
        );
  }

  static const _invoiceNotes = [
    'Consultation and clinical assessment',
    'Follow-up review',
    'Laboratory panel and processing',
    'Chronic care review',
    'Diagnostic imaging',
    'Vaccination and administration',
  ];

  Future<int> _seedVisitRecords(
    _Patient p,
    _Staff doc,
    DateTime at,
    String appointmentId,
  ) async {
    var records = 0;

    await _db
        .into(_db.medicalRecords)
        .insert(
          MedicalRecordsCompanion.insert(
            id: 'rec_${p.id}_${at.millisecondsSinceEpoch}',
            appointmentId: Value(appointmentId),
            patientId: p.id,
            recordType: RecordType.visitNote,
            title: 'Clinic visit',
            occurredAt: at,
            authorStaffId: Value(doc.id),
            body: Value(
              'Reviewed ${p.conditions.isEmpty ? "general health" : p.conditions.map((c) => c.name).join(", ")}. '
              'Plan discussed, medications continued.',
            ),
            sourceFacility: Value(_pick(facilities)),
          ),
        );
    records++;

    // Roughly a third of visits order imaging (P10-03).
    if (_rng.nextDouble() < 0.32) {
      final study = _pick(imagingStudies);
      await _db
          .into(_db.medicalRecords)
          .insert(
            MedicalRecordsCompanion.insert(
              id: 'rec_${p.id}_${at.millisecondsSinceEpoch}_img',
              appointmentId: Value(appointmentId),
              patientId: p.id,
              recordType: RecordType.imaging,
              title: study.name,
              occurredAt: at.add(const Duration(days: 1)),
              authorStaffId: Value(doc.id),
              body: Value(study.findings),
              sourceFacility: Value(_pick(facilities)),
            ),
          );
      records++;
    }

    // Vitals at every visit.
    final progress = _monthsSinceStart(at) / 24.0;
    await _db
        .into(_db.vitals)
        .insert(
          VitalsCompanion.insert(
            id: 'vit_${p.id}_${at.millisecondsSinceEpoch}',
            appointmentId: Value(appointmentId),
            patientId: p.id,
            recordedAt: at,
            systolic: Value(
              _vital(120, p, 'Systolic BP', progress, spread: 10, drift: 18),
            ),
            diastolic: Value(
              _vital(78, p, 'Diastolic BP', progress, spread: 6, drift: 10),
            ),
            heartRate: Value(68 + _rng.nextInt(20)),
            weightKg: Value(
              (62 +
                      _rng.nextInt(38) +
                      progress * (p.hasCondition('Obesity') ? 6 : 1))
                  .toDouble(),
            ),
            heightCm: Value((155 + _rng.nextInt(35)).toDouble()),
            spo2: Value(
              p.hasCondition('Asthma')
                  ? 94 + _rng.nextInt(4)
                  : 97 + _rng.nextInt(3),
            ),
            glucose: Value(
              _vitalD(
                5.0,
                p,
                'Fasting Glucose',
                progress,
                spread: 0.6,
                drift: 2.2,
              ),
            ),
            recordedByStaffId: Value(doc.id),
          ),
        );

    // Chronic reviews order a lab panel.
    if (p.conditions.isNotEmpty && _rng.nextDouble() < 0.7) {
      final recId = 'rec_${p.id}_${at.millisecondsSinceEpoch}_lab';
      await _db
          .into(_db.medicalRecords)
          .insert(
            MedicalRecordsCompanion.insert(
              id: recId,
              appointmentId: Value(appointmentId),
              patientId: p.id,
              recordType: RecordType.labResult,
              title: 'Laboratory panel',
              occurredAt: at,
              authorStaffId: Value(doc.id),
              sourceFacility: Value(_pick(facilities)),
            ),
          );
      records++;

      final ordered = _sample(analytes, 4 + _rng.nextInt(5));
      for (final a in ordered) {
        final drifts = p.conditions.any((c) => c.raises.contains(a.name));
        final lowers = p.conditions.any((c) => c.lowers.contains(a.name));
        var value =
            a.healthyMean + (_rng.nextDouble() - 0.5) * (a.high - a.low) * 0.5;
        if (drifts) value += (a.high - a.healthyMean) * (0.4 + progress * 1.1);
        if (lowers) value -= (a.healthyMean - a.low) * (0.4 + progress * 1.1);
        value = double.parse(value.toStringAsFixed(2));

        final flag = _classify(value, a.low, a.high);
        await _db
            .into(_db.labValues)
            .insert(
              LabValuesCompanion.insert(
                id: 'lab_${recId}_${a.name.hashCode.toUnsigned(16)}',
                recordId: recId,
                analyte: a.name,
                value: value,
                unit: Value(a.unit),
                refLow: Value(a.low),
                refHigh: Value(a.high),
                abnormalFlag: Value(flag),
              ),
            );
      }
    }

    return records;
  }

  // --- correlation helpers ---------------------------------------------

  double _noShowProbability(_Patient p, {required int leadDays}) {
    // Base tendency + longer lead time + a small age effect. Monotonic and
    // learnable — mirrors tools/ml/generate_dataset.py::hidden_probability.
    var x = p.noShowTendency;
    x += (leadDays.clamp(0, 45) / 45) * 0.35;
    if (p.age < 25) x += 0.06;
    if (p.conditions.isNotEmpty) x -= 0.05;
    return x.clamp(0.02, 0.92);
  }

  AppointmentStatus _appointmentStatus(
    _Patient p, {
    required bool isFuture,
    required int leadDays,
  }) {
    if (isFuture) {
      return leadDays < 7 && _rng.nextDouble() < 0.5
          ? AppointmentStatus.confirmed
          : AppointmentStatus.booked;
    }
    final pNoShow = _noShowProbability(p, leadDays: 10);
    final r = _rng.nextDouble();
    if (r < pNoShow * 0.85) return AppointmentStatus.noShow;
    if (r < pNoShow * 0.85 + 0.05) return AppointmentStatus.cancelled;
    return AppointmentStatus.completed;
  }

  /// Demo demand pattern: mornings book up first, with a smaller late-
  /// afternoon peak after work. Picked uniformly, so repeats weight an hour.
  static const _demoHours = [
    8, 9, 9, 10, 10, 10, 11, 11, 12, 13, 14, 15, 16, 16, 17, 17, 18, 19, //
  ];

  /// Minutes from the booked time to being called in: the busy late
  /// morning runs behind, early and mid-afternoon run close to time. Uses
  /// its own generator so the rest of the demo data is unchanged.
  int _demoWait(int hour) {
    final (base, spread) = switch (hour) {
      10 || 11 => (20, 20),
      12 || 16 || 17 => (10, 12),
      _ => (2, 8),
    };
    return base + _patternRng.nextInt(spread + 1);
  }

  int _vital(
    int base,
    _Patient p,
    String metric,
    double progress, {
    required int spread,
    required int drift,
  }) {
    var v = base + _rng.nextInt(spread * 2) - spread;
    if (p.conditions.any((c) => c.raises.contains(metric))) {
      v += (drift * (0.4 + progress)).round();
    }
    return v;
  }

  double _vitalD(
    double base,
    _Patient p,
    String metric,
    double progress, {
    required double spread,
    required double drift,
  }) {
    var v = base + (_rng.nextDouble() - 0.5) * spread * 2;
    if (p.conditions.any((c) => c.raises.contains(metric))) {
      v += drift * (0.4 + progress);
    }
    return double.parse(v.toStringAsFixed(1));
  }

  AbnormalFlag _classify(double v, double low, double high) {
    if (v < low) {
      return v < low * 0.75 ? AbnormalFlag.critical : AbnormalFlag.low;
    }
    if (v > high) {
      return v > high * 1.5 ? AbnormalFlag.critical : AbnormalFlag.high;
    }
    return AbnormalFlag.normal;
  }

  RiskBand _band(double p) =>
      p > 0.66 ? RiskBand.high : (p >= 0.33 ? RiskBand.medium : RiskBand.low);

  int _monthsSinceStart(DateTime d) =>
      (d.year - _historyStart.year) * 12 + d.month - _historyStart.month;

  // --- primitives ------------------------------------------------------

  Future<void> _insertUser({
    required String id,
    required UserRole role,
    required String fullName,
    required String email,
    required bool male,
    DateTime? dob,
    String? nationalId,
  }) async {
    final salt = List<int>.generate(16, (_) => _rng.nextInt(256));
    final pw = _hasher.hashNew(demoPassword, salt: salt);
    await _db
        .into(_db.users)
        .insert(
          UsersCompanion.insert(
            id: id,
            role: role,
            fullName: fullName,
            email: email.toLowerCase(),
            passwordHash: pw.hash,
            passwordSalt: pw.salt,
            phone: Value('+973 3${_digits(7)}'),
            dob: Value(dob),
            gender: Value(male ? Gender.male : Gender.female),
            nationalId: Value(nationalId),
            createdAt: Value(_historyStart),
          ),
        );
  }

  String _fullName({required bool male}) {
    final arabic = _rng.nextDouble() < 0.75;
    final first = arabic
        ? _pick(male ? arabicMaleFirst : arabicFemaleFirst)
        : _pick(male ? englishMaleFirst : englishFemaleFirst);
    return '$first ${_pick(familyNames)}';
  }

  T _pick<T>(List<T> xs) => xs[_rng.nextInt(xs.length)];

  List<T> _sample<T>(List<T> xs, int n) {
    final copy = [...xs]..shuffle(_rng);
    return copy.take(n.clamp(0, xs.length)).toList();
  }

  int _weighted(List<double> weights) {
    final r = _rng.nextDouble();
    var acc = 0.0;
    for (var i = 0; i < weights.length; i++) {
      acc += weights[i];
      if (r < acc) return i;
    }
    return weights.length - 1;
  }

  String _digits(int n) => List.generate(n, (_) => _rng.nextInt(10)).join();

  // --- teardown ------------------------------------------------------

  Future<int> _currentSeedVersion() async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((s) => s.id.equals(1))).getSingleOrNull();
    return row?.seedVersion ?? 0;
  }

  Future<void> _setSeedVersion(int v) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion(
            id: const Value(1),
            seedVersion: Value(v),
            updatedAt: Value(DateTime.now()),
          ),
        );
  }

  Future<void> _wipe() async {
    // A full demo-dataset reset is the one place the append-only audit log
    // may be cleared: lift its delete guard, wipe, and reinstall it below.
    await _db.customStatement(
      'DROP TRIGGER IF EXISTS ${AppDatabase.auditNoDeleteTrigger}',
    );
    // The payment ledger is permanent for the same reason.
    await _db.customStatement(
      'DROP TRIGGER IF EXISTS ${AppDatabase.paymentNoDeleteTrigger}',
    );
    // So are signed notes and their amendments.
    for (final trigger in AppDatabase.signedNoteDeleteTriggers) {
      await _db.customStatement('DROP TRIGGER IF EXISTS $trigger');
    }
    // Children first; app_settings kept (holds seedVersion).
    final tables = <TableInfo<Table, Object?>>[
      _db.staffMessages,
      _db.documentCopyConfirmations,
      _db.medicationDispenses,
      _db.pharmacyStockBatches,
      _db.dentalChartEntries,
      _db.careTeamAssignments,
      _db.staffCredentials,
      _db.medicationClarifications,
      _db.staffConversationMembers,
      _db.staffConversations,
      _db.nursingIntakes,
      _db.staffShifts,
      _db.encounterParticipants,
      _db.clinicRooms,
      _db.clinicConfigurations,
      _db.documentDeliveryEvents,
      _db.documentArtifacts,
      _db.documentVerifications,
      _db.issuedDocumentVersions,
      _db.documentRequests,
      _db.documentTemplates,
      _db.scopedGrants,
      _db.taskHistory,
      _db.taskSources,
      _db.outboxEvents,
      _db.idempotencyRecords,
      _db.paymentTransactions,
      _db.simulatedGatewayCharges,
      _db.documentFiles,
      _db.signedNoteAmendments,
      _db.signedNotes,
      _db.encounterDrafts,
      _db.resultReviews,
      _db.labValues,
      _db.reminders,
      _db.riskFlags,
      _db.staffTasks,
      _db.aiSummaries,
      _db.notifications,
      _db.paymentMethods,
      _db.feedbacks,
      _db.aiUsageLog,
      _db.vitals,
      _db.medications,
      _db.medicalRecords,
      _db.invoices,
      _db.walkInTickets,
      _db.referralRequests,
      _db.appointments,
      _db.scheduleTemplates,
      _db.auditLog,
      _db.patientProfiles,
      _db.staffProfiles,
      _db.users,
      _db.departments,
    ];
    for (final t in tables) {
      await _db.delete(t).go();
    }
    await _db.installIntegrityRules();
  }

  static const _bloodTypes = ['O+', 'O-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-'];
  static const _allergens = [
    'Penicillin',
    'Peanuts',
    'Aspirin',
    'Latex',
    'Sulfa drugs',
    'Shellfish',
  ];
}

class _Staff {
  const _Staff(this.id, this.departmentId, this.roomNumber);
  final String id;
  final String departmentId;

  /// `[department letter]-[sequence within the department]`, matching
  /// `AppointmentRepositoryImpl._assignRoomNumber`. A doctor always works the
  /// same room, so every appointment with them inherits it.
  final String roomNumber;
}

class _Patient {
  _Patient({
    required this.id,
    required this.age,
    required this.conditions,
    required this.noShowTendency,
  });
  final String id;
  final int age;
  final List<ConditionSeed> conditions;
  final double noShowTendency;

  bool hasCondition(String name) => conditions.any((c) => c.name == name);
}
