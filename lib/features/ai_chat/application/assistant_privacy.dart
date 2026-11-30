/// Strips personal identifiers from text before it leaves the device for
/// MyHealth AI. The gateway redacts again (services/report_ai/
/// assistant_guard.mjs); doing it here too means identifiers are not sent
/// at all.
library;

final _rules = <(RegExp, String Function(Match))>[
  (RegExp(r'\b[\w.+-]+@[\w-]+(\.[\w-]+)+\b'), (_) => '[email]'),
  (RegExp(r'https?://\S+|www\.\S+', caseSensitive: false), (_) => '[link]'),
  (
    RegExp(
      r'\b\d{4}[-/.]\d{1,2}[-/.]\d{1,2}\b|\b\d{1,2}[-/.]\d{1,2}[-/.]\d{2,4}\b',
    ),
    (_) => '[date]',
  ),
  (RegExp(r'(?:\+|00)\d[\d\s-]{6,16}\d'), (_) => '[phone]'),
  (
    RegExp(r'\b\d[\d\s-]{4,}\d\b'),
    (m) => m[0]!.replaceAll(RegExp(r'\D'), '').length >= 6 ? '[number]' : m[0]!,
  ),
  (RegExp('[٠-٩]{6,}'), (_) => '[number]'),
  (
    RegExp(
      r"\b(my name is|i am called|i'?m called|call me)\s+[\p{L}'-]+(\s+[\p{L}'-]+)?",
      caseSensitive: false,
      unicode: true,
    ),
    (m) => '${m[1]} [name]',
  ),
  (
    RegExp(r'(اسمي|إسمي)\s+\p{L}+(\s+\p{L}+)?', unicode: true),
    (m) => '${m[1]} [name]',
  ),
];

const _idLabels = [
  'patient', 'patient name', 'name', 'full name', 'surname', 'first name', //
  'last name', 'cpr', 'cpr no', 'cpr number', 'id', 'id no', 'id number',
  'national id', 'passport', 'passport no', 'mrn', 'file no', 'file number',
  'record no', 'record number', 'patient id', 'dob', 'd.o.b', 'date of birth',
  'birth date', 'age', 'sex', 'gender', 'address', 'phone', 'mobile', 'tel',
  'telephone', 'email', 'e-mail', 'nationality', 'doctor', 'physician',
  'consultant', 'clinician', 'referring doctor', 'signed by', 'issued by',
  'employer', 'company', 'الاسم', 'اسم المريض', 'المريض', 'الرقم الشخصي',
  'رقم الهوية', 'الهوية', 'رقم الملف', 'تاريخ الميلاد', 'العمر', 'الجنس',
  'العنوان', 'الهاتف', 'الجوال', 'رقم الهاتف', 'البريد', 'البريد الإلكتروني',
  'الجنسية', 'الطبيب', 'الطبيب المعالج', 'جهة العمل',
];

final _idLine = RegExp(
  '^(\\s*(?:${_idLabels.map(RegExp.escape).join('|')})\\.?\\s*[:：\\-–]\\s*)(.+)\$',
  multiLine: true,
  caseSensitive: false,
  unicode: true,
);

/// A document's text with its identity lines ("Patient Name: …", "CPR: …",
/// "Date of Birth: …", clinicians' names…) blanked and every other
/// identifier removed — the only form in which document text is sent to
/// MyHealth AI. The gateway applies the same rules again.
///
/// [names] are names the app knows belong to people in the conversation
/// (the signed-in patient's own name): removed wherever they appear, even
/// without a label. Other unlabelled names cannot be recognised, which is
/// why the chat tells the patient what was sent.
String redactDocumentText(String text, {Iterable<String> names = const []}) {
  var out = text.replaceAllMapped(_idLine, (m) => '${m[1]}[removed]');
  for (final part in {
    for (final name in names)
      for (final word in name.split(RegExp(r'\s+')))
        if (word.length >= 3) word,
  }) {
    out = out.replaceAll(
      RegExp(
        '(?<![\\p{L}])${RegExp.escape(part)}(?![\\p{L}])',
        caseSensitive: false,
        unicode: true,
      ),
      '[name]',
    );
  }
  return redactPersonalText(out);
}

/// [text] with emails, links, dates, phone and ID numbers, and self-stated
/// names replaced by placeholders.
String redactPersonalText(String text) {
  var out = text;
  for (final (pattern, replace) in _rules) {
    out = out.replaceAllMapped(pattern, replace);
  }
  return out;
}
