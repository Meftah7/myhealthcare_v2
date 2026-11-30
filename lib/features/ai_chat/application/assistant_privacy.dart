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

const _inlineLabels = [
  'patient id', 'id', 'cpr', 'dob', 'date of birth', 'born', 'age', 'mrn', //
  'verification code', 'licence no', 'license no', 'licence', 'license',
  'issued by', 'signed by', 'clinician', 'doctor', 'physician', 'consultant',
  'document reference', 'reference', 'document id',
  'blood type', 'الرقم', 'الرقم الشخصي', 'تاريخ الميلاد', 'العمر', 'رمز التحقق',
  'رقم الترخيص', 'صادرة عن', 'الطبيب', 'فصيلة الدم',
  'المرجع', 'مرجع المستند', 'معرّف المستند',
];

/// The same identifiers without a colon, at a line start or after a "·"
/// separator in the clinic PDF's patient strip.
final _inline = RegExp(
  '(^[ \\t]*|[·•|;][ \\t]*)(${_inlineLabels.map(RegExp.escape).join('|')})'
  r'(?![ \t]+(?:(?:notes|summary)[ \t]*$|ranges?\b|intervals?\b))'
  r'\.?[ \t:：]+(?![ \t:：])([^·•|;\r\n]+)',
  multiLine: true,
  caseSensitive: false,
  unicode: true,
);

/// The PDF extractor can put these values on the line after their labels.
final _splitField = RegExp(
  r'^([ \t]*(?:PATIENT|المريض|(?:Licen[cs]e no\.?|Verification code|رقم الترخيص|رمز التحقق)[ \t:：]*)[ \t]*\r?\n)[^\r\n]+',
  multiLine: true,
  unicode: true,
);
final _noAllergies = RegExp(
  r'^[ \t]*(?:No known allergies recorded\.?|لا توجد حساسية مسجلة\.?)[ \t]*$',
  multiLine: true,
  caseSensitive: false,
  unicode: true,
);

const _profileLabels = [
  'conditions', 'current medications', 'allergies', 'known allergies', //
];

/// A patient's profile printed on a clinic document (conditions, current
/// medicines, allergies), up to a blank line or the next ALL-CAPS heading.
final _profileVariants = [
  for (final label in _profileLabels) ...[
    label,
    label.toUpperCase(),
    '${label[0].toUpperCase()}${label.substring(1)}',
  ],
  'الحالات المزمنة',
  'الحالات',
  'الأمراض المزمنة',
  'الأدوية الحالية',
  'الحساسية',
].map(RegExp.escape).join('|');
final _profileEnd =
    '[ \\t]*(?:$_profileVariants|عن هذه الوثيقة|Reason|From|To \\(inclusive\\)|'
    r'Total|Reference|Issued by|Verification code)(?=[ \t:：]|\r?$)';
final _profileBlock = RegExp(
  '^([ \\t]*(?:$_profileVariants)(?:[ \\t:：]+|[ \\t]*\\r?\\n(?!$_profileEnd)))'
  '(?![ \\t:：])[^\\r\\n]+(?:\\r?\\n(?![ \\t]*\\r?\$|$_profileEnd|'
  r'[\p{Lu}\d &/]{4,}\r?$)[^\r\n]+)*',
  multiLine: true,
  unicode: true,
);

/// Identifier-shaped tokens: UUIDs, snake_case IDs, verification codes and
/// licence numbers.
final _idTokens = [
  RegExp(
    r'\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b',
    caseSensitive: false,
  ),
  RegExp(r'\b[A-Za-z]+_[A-Za-z0-9_-]*\d[A-Za-z0-9_-]*\b'),
  RegExp(r'\b[A-Z0-9]{4,}-[A-Z0-9]{4,}\b'),
  RegExp(r'\b(?=[A-Z0-9]*\d)(?=[A-Z0-9]*[A-Z])[A-Z0-9]{8,}\b'),
  RegExp(r'\b[A-Z]{1,4}-\d{3,}\b'),
];

final _doctor = RegExp(
  r"\b(Dr|Doctor)\.?[ \t]+\p{Lu}[\p{L}'-]+(?:[ \t]+\p{Lu}[\p{L}'-]+){0,2}",
  unicode: true,
);

/// Removes identifying fields and profile details before a document is sent
/// to MyHealth AI. The gateway applies the same rules.
///
/// The app also removes known [names] wherever they occur.
String redactDocumentText(String text, {Iterable<String> names = const []}) {
  var out = text
      .replaceAllMapped(_idLine, (m) => '${m[1]}[removed]')
      .replaceAllMapped(_splitField, (m) => '${m[1]}[removed]')
      .replaceAll(_noAllergies, '[removed]')
      .replaceAllMapped(_profileBlock, (m) => '${m[1]}[removed]')
      .replaceAllMapped(_inline, (m) => '${m[1]}${m[2]} [removed]')
      .replaceAllMapped(_doctor, (m) => '${m[1]} [name]');
  for (final pattern in _idTokens) {
    out = out.replaceAll(pattern, '[id]');
  }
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
