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

/// [text] with emails, links, dates, phone and ID numbers, and self-stated
/// names replaced by placeholders.
String redactPersonalText(String text) {
  var out = text;
  for (final (pattern, replace) in _rules) {
    out = out.replaceAllMapped(pattern, replace);
  }
  return out;
}
