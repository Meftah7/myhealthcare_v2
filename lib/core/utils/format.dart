library;

import 'package:intl/intl.dart';

import '../../domain/enums.dart';

bool get _ar => Intl.getCurrentLocale().startsWith('ar');

const _easternArabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

String localizeDigits(String s) {
  if (!_ar) return s;
  final buffer = StringBuffer();
  for (final rune in s.runes) {
    if (rune >= 0x30 && rune <= 0x39) {
      buffer.write(_easternArabicDigits[rune - 0x30]);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

String fmtDate(DateTime d) =>
    localizeDigits(DateFormat('d MMM yyyy').format(d));

String fmtWeekdayName(int weekday) =>
    DateFormat('EEEE').format(DateTime(2024, 1, weekday));

String fmtMinutes(int minutes) {
  final h = (minutes ~/ 60).toString().padLeft(2, '0');
  final m = (minutes % 60).toString().padLeft(2, '0');
  return localizeDigits('$h:$m');
}

String fmtShortDate(DateTime d) =>
    localizeDigits(DateFormat('d MMM').format(d));
String fmtDateTime(DateTime d) =>
    localizeDigits(DateFormat('d MMM yyyy · HH:mm').format(d));
String fmtMonthYear(DateTime d) =>
    localizeDigits(DateFormat('MMMM yyyy').format(d));
String fmtTime(DateTime d) => localizeDigits(DateFormat('HH:mm').format(d));

String clinicianName(String fullName) {
  var trimmed = fullName.trim();
  if (trimmed.startsWith('Dr ')) trimmed = trimmed.substring(3);
  if (trimmed.startsWith('د. ')) trimmed = trimmed.substring(3);
  return _ar ? 'د. $trimmed' : 'Dr $trimmed';
}

String fmtBhd(double amount) =>
    'BHD ${localizeDigits(NumberFormat('#,##0.000', 'en').format(amount))}';

String staffDisplayName(String fullName, String? jobTitle) =>
    (StaffRole.parse(jobTitle)?.takesAppointments ?? false)
    ? clinicianName(fullName)
    : fullName.trim();

String visitTypeLabel(VisitType t) => _ar
    ? switch (t) {
        VisitType.newPatient => 'مريض جديد',
        VisitType.followUp => 'متابعة',
        VisitType.routineCheckup => 'فحص روتيني',
        VisitType.chronicCareReview => 'مراجعة رعاية مرض مزمن',
        VisitType.urgentCare => 'رعاية عاجلة',
        VisitType.procedure => 'إجراء طبي',
        VisitType.vaccination => 'تطعيم',
        VisitType.labOnly => 'فحص مخبري فقط',
      }
    : switch (t) {
        VisitType.newPatient => 'New patient',
        VisitType.followUp => 'Follow-up',
        VisitType.routineCheckup => 'Routine check-up',
        VisitType.chronicCareReview => 'Chronic care review',
        VisitType.urgentCare => 'Urgent care',
        VisitType.procedure => 'Procedure',
        VisitType.vaccination => 'Vaccination',
        VisitType.labOnly => 'Lab only',
      };

String greeting(String name, {DateTime? now}) {
  final h = (now ?? DateTime.now()).hour;
  if (_ar) {
    final part = h < 12 ? 'صباح الخير' : 'مساء الخير';
    return '$part، $name';
  }
  final part = h < 12
      ? 'Good morning'
      : h < 18
      ? 'Good afternoon'
      : 'Good evening';
  return '$part, $name';
}

String fmtTimeAgo(DateTime d, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(d);
  if (diff.inMinutes < 1) return _ar ? 'الآن' : 'just now';
  if (diff.inMinutes < 60) {
    return localizeDigits(_ar ? '${diff.inMinutes} د' : '${diff.inMinutes}m');
  }
  if (diff.inHours < 24) {
    return localizeDigits(_ar ? '${diff.inHours} س' : '${diff.inHours}h');
  }
  if (diff.inDays < 7) {
    return localizeDigits(_ar ? '${diff.inDays} ي' : '${diff.inDays}d');
  }
  return localizeDigits(DateFormat('d MMM yyyy').format(d));
}

String fmtRelativeDay(DateTime d) {
  final now = DateTime.now();
  final day = DateTime(d.year, d.month, d.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = day.difference(today).inDays;
  return switch (diff) {
    0 => _ar ? 'اليوم' : 'Today',
    1 => _ar ? 'غداً' : 'Tomorrow',
    -1 => _ar ? 'أمس' : 'Yesterday',
    _ when diff > 1 && diff < 7 => localizeDigits(DateFormat('EEEE').format(d)),
    _ => localizeDigits(DateFormat('d MMM yyyy').format(d)),
  };
}
