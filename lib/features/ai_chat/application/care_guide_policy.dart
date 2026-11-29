import '../../../services/ai/report_ai_client.dart';

bool asksAboutGuidePrivacy(String text) => RegExp(
  r'deep\s*seek|ديب\s*سيك|\b(?:send|sent|share|shared|upload|uploaded)\b.{0,60}\b(?:external ai|provider|outside the app)\b',
  caseSensitive: false,
).hasMatch(text);

bool isDirectGuideAction(String text) => RegExp(
  r'^\s*(?:(?:please\s+)?(?:open|show me|take me to|go to)\b|(?:افتح|أرني|اذهب)(?:\s|$))',
  caseSensitive: false,
).hasMatch(text);

CareGuideTopic? appGuideTopic(String text) {
  if (!RegExp(
    r'\b(?:myhealth|how (?:do|can|to)|where (?:do|can|is|are)|open|show me|go to|take me to)\b|كيف|أين|وين|افتح|أرني',
    caseSensitive: false,
  ).hasMatch(text))
    return null;
  if (RegExp(
    r'\b(?:appointments?|book(?:ing)? a visit|reschedule)\b|موعد|مواعيد|حجز زيارة',
    caseSensitive: false,
  ).hasMatch(text)) {
    return RegExp(
          r'\bbook(?:ing)?\b|احجز|أحجز|حجز',
          caseSensitive: false,
        ).hasMatch(text)
        ? CareGuideTopic.bookAppointment
        : CareGuideTopic.manageAppointment;
  }
  for (final (topic, pattern) in const [
    (
      CareGuideTopic.messageCareTeam,
      r'\bmessage(?:s| my| the)?\b|مراسلة|رسائل',
    ),
    (
      CareGuideTopic.viewPayments,
      r'\b(?:invoice|payment|billing)s?\b|فاتورة|فواتير|مدفوعات',
    ),
    (
      CareGuideTopic.viewDocuments,
      r'\bsick[ -]leave\b|إجازة مرضية|الإجازات المرضية',
    ),
    (
      CareGuideTopic.viewRecords,
      r'\b(?:health records?|records?|my (?:lab )?results)\b|السجلات|نتائجي',
    ),
  ]) {
    if (RegExp(pattern, caseSensitive: false).hasMatch(text)) return topic;
  }
  return null;
}

const _reportTopics = [
  (
    CareGuideTopic.hemoglobin,
    r'\b(?:ha?emoglobin|hgb)\b|هيموغلوبين|هيموجلوبين|الهيموغلوبين',
  ),
  (CareGuideTopic.hba1c, r'\bhba1c\b|السكر التراكمي'),
  (CareGuideTopic.glucose, r'\b(?:blood )?glucose\b|الجلوكوز|الغلوكوز'),
  (CareGuideTopic.creatinine, r'\bcreatinine\b|الكرياتينين'),
];

CareGuideTopic? reportGuideTopic(String text) {
  for (final (topic, pattern) in _reportTopics) {
    if (RegExp(pattern, caseSensitive: false).hasMatch(text)) return topic;
  }
  return null;
}

bool reportGuideTopicFor({
  required String text,
  required CareGuideTopic topic,
}) => _reportTopics.any(
  (entry) =>
      entry.$1 == topic &&
      RegExp(entry.$2, caseSensitive: false).hasMatch(text),
);

List<String> conservativeReportFindings(String text, {required bool arabic}) {
  final findings = <String>[];
  for (final (topic, pattern) in _reportTopics) {
    final row = RegExp(
      r'^\s*(?:' +
          pattern +
          r')\s*[:|]?\s*([0-9]+(?:[.,][0-9]+)?)\s*'
              r'(g/dL|g/L|mg/dL|mmol/L|µmol/L|%)'
              r'(?:\s+(?:[0-9]+(?:[.,][0-9]+)?\s*[–-]\s*[0-9]+(?:[.,][0-9]+)?))?'
              r'(?:\s+(High|Low|مرتفع|منخفض))?\s*$',
      caseSensitive: false,
    );
    final matches = text.split('\n').map(row.firstMatch).nonNulls.toList();
    if (matches.length != 1) continue;
    final match = matches.single;
    final value = match[1]!;
    final unit = match[2]!;
    final flag = match[3];
    final label = guideTopicLabel(topic, arabic);
    final reported = arabic
        ? 'يعرض التقرير $label بقيمة $value $unit.'
        : 'Your report lists $label as $value $unit.';
    findings.add(
      flag == null
          ? reported
          : '$reported ${arabic ? 'يصنف التقرير النتيجة بأنها ${flag.toLowerCase() == 'high' || flag == 'مرتفع' ? 'مرتفعة' : 'منخفضة'}.' : 'Your report marks this as ${flag == 'مرتفع'
                      ? 'high'
                      : flag == 'منخفض'
                      ? 'low'
                      : flag.toLowerCase()}.'}',
    );
  }
  return findings;
}

bool asksForTestDefinition(String text) =>
    RegExp(
      r'^\s*(?:(?:what (?:is|does the test measure|does .{1,35} measure)|define)\b|ما هو|ما معنى|ماذا يقيس)',
      caseSensitive: false,
    ).hasMatch(text) &&
    !RegExp(
      r'\b(?:my|normal|high|low|dangerous|dose|treatment)\b|نتيجتي|مرتفع|منخفض|علاج',
      caseSensitive: false,
    ).hasMatch(text);

String guideTopicLabel(CareGuideTopic topic, bool ar) => switch (topic) {
  CareGuideTopic.bookAppointment => ar ? 'حجز موعد' : 'booking an appointment',
  CareGuideTopic.manageAppointment =>
    ar ? 'تعديل موعد' : 'changing an appointment',
  CareGuideTopic.viewRecords => ar ? 'عرض السجلات' : 'finding records',
  CareGuideTopic.messageCareTeam =>
    ar ? 'مراسلة فريق الرعاية' : 'messaging the care team',
  CareGuideTopic.viewPayments => ar ? 'المدفوعات' : 'viewing bills',
  CareGuideTopic.viewDocuments =>
    ar ? 'مستندات العيادة' : 'finding clinic documents',
  CareGuideTopic.hemoglobin => ar ? 'الهيموغلوبين' : 'hemoglobin',
  CareGuideTopic.hba1c => ar ? 'السكر التراكمي' : 'HbA1c',
  CareGuideTopic.glucose => ar ? 'سكر الدم' : 'blood glucose',
  CareGuideTopic.creatinine => ar ? 'الكرياتينين' : 'creatinine',
};
