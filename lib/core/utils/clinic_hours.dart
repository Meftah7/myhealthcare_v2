library;

import '../../app/settings/ui_prefs.dart';

bool isClinicDay(DateTime d, ClinicSchedule schedule) =>
    schedule.openDays.contains(d.weekday);

DateTime nextClinicDay(DateTime from, ClinicSchedule schedule) {
  var d = from.add(const Duration(days: 1));
  while (!isClinicDay(d, schedule)) {
    d = d.add(const Duration(days: 1));
  }
  return d;
}

bool isWithinClinicHours(DateTime t, ClinicSchedule schedule) =>
    t.hour >= schedule.openHour &&
    (t.hour < schedule.closeHour ||
        (t.hour == schedule.closeHour && t.minute == 0));
