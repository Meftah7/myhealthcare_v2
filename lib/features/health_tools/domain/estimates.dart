library;

import 'dart:math' as math;

enum Sex { male, female }

const minCycleDays = 21;
const maxCycleDays = 35;

class IdealWeightEstimate {
  const IdealWeightEstimate({
    required this.devineKg,
    required this.healthyMinKg,
    required this.healthyMaxKg,
  });

  final double devineKg;
  final double healthyMinKg;
  final double healthyMaxKg;
}

IdealWeightEstimate? idealWeight({required Sex sex, required double heightCm}) {
  if (!heightCm.isFinite || heightCm < 152.4 || heightCm > 220) return null;
  final inchesOver5ft = (heightCm / 2.54) - 60;
  final base = sex == Sex.male ? 50.0 : 45.5;
  final m = heightCm / 100;
  return IdealWeightEstimate(
    devineKg: base + 2.3 * inchesOver5ft,
    healthyMinKg: 18.5 * m * m,
    healthyMaxKg: 24.9 * m * m,
  );
}

double? navyBodyFat({
  required Sex sex,
  required double heightCm,
  required double neckCm,
  required double waistCm,
  double? hipCm,
}) {
  bool ok(double v, double lo, double hi) => v.isFinite && v >= lo && v <= hi;
  if (!ok(heightCm, 120, 230) || !ok(neckCm, 20, 70) || !ok(waistCm, 40, 200)) {
    return null;
  }
  final double result;
  if (sex == Sex.male) {
    final d = waistCm - neckCm;
    if (d <= 0) return null;
    result =
        495 / (1.0324 - 0.19077 * _log10(d) + 0.15456 * _log10(heightCm)) - 450;
  } else {
    final hip = hipCm;
    if (hip == null || !ok(hip, 50, 200)) return null;
    final d = waistCm + hip - neckCm;
    if (d <= 0) return null;
    result =
        495 / (1.29579 - 0.35004 * _log10(d) + 0.22100 * _log10(heightCm)) -
        450;
  }
  if (!result.isFinite || result < 2 || result > 60) return null;
  return result;
}

double _log10(double x) => math.log(x) / math.ln10;

class DueDateEstimate {
  const DueDateEstimate({
    required this.dueDate,
    required this.gestationWeeks,
    required this.gestationDays,
  });

  final DateTime dueDate;
  final int gestationWeeks;
  final int gestationDays;
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

DueDateEstimate? dueDate({
  required DateTime lmp,
  required DateTime today,
  int cycleDays = 28,
}) {
  final start = _day(lmp);
  final now = _day(today);
  if (cycleDays < minCycleDays || cycleDays > maxCycleDays) return null;
  if (start.isAfter(now)) return null;
  final elapsed = now.difference(start).inDays;
  if (elapsed > 42 * 7) return null;
  final due = DateTime(
    start.year,
    start.month,
    start.day + 280 + (cycleDays - 28),
  );
  return DueDateEstimate(
    dueDate: due,
    gestationWeeks: elapsed ~/ 7,
    gestationDays: elapsed % 7,
  );
}

class FertilityEstimate {
  const FertilityEstimate({
    required this.ovulation,
    required this.fertileStart,
    required this.fertileEnd,
    required this.nextPeriod,
  });

  final DateTime ovulation;
  final DateTime fertileStart;
  final DateTime fertileEnd;
  final DateTime nextPeriod;
}

FertilityEstimate? fertileWindow({
  required DateTime lmp,
  required DateTime today,
  required int cycleDays,
}) {
  final start = _day(lmp);
  final now = _day(today);
  if (cycleDays < minCycleDays || cycleDays > maxCycleDays) return null;
  if (start.isAfter(now)) return null;
  if (now.difference(start).inDays > cycleDays + 14) return null;
  DateTime add(int days) => DateTime(start.year, start.month, start.day + days);
  final ovulationDay = cycleDays - 14;
  return FertilityEstimate(
    ovulation: add(ovulationDay),
    fertileStart: add(ovulationDay - 5),
    fertileEnd: add(ovulationDay),
    nextPeriod: add(cycleDays),
  );
}
