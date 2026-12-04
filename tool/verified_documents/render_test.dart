// Renders the FICTIONAL demo documents of the MyHealth AI verified-document
// registry with the app's own PDF builders, so each one is exactly what a
// patient downloads in the app:
//
//   sickLeave     sickLeavePdf           (Documents → sick leave certificate)
//   record        recordSummaryPdf       (Records → a lab result)
//   radiology     radiologyReportPdf     (Records → an imaging report)
//   referral      referralLetterPdf      (Records → a referral letter)
//   visitSummary  visitSummaryPdf        (Appointments → visit summary)
//   visitReport   IssuedSickLeavePdf     (the signed visit report layout)
//   issued        IssuedSickLeavePdf     (issued prescription copy, finance
//                                         statement, fitness, attendance)
//
//   node tools/verified_documents.mjs prepare
//   flutter test tool/verified_documents/render_test.dart
//   node tools/verified_documents.mjs seal
//
// Not part of the normal test suite (it lives under tool/).

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/domain/entities/entities.dart';
import 'package:myhealthcare/domain/enums.dart';
import 'package:myhealthcare/services/pdf/clinic_pdf.dart';
import 'package:myhealthcare/services/pdf/issued_sick_leave_pdf.dart';
import 'package:myhealthcare/services/pdf/reports.dart';

DateTime _date(Object? v) => DateTime.parse(v! as String);

PdfIdentity _identity(Map<String, dynamic> p) => PdfIdentity(
  name: p['name'] as String,
  patientId: p['patientId'] as String,
  dob: p['dob'] == null ? null : _date(p['dob']),
  bloodType: p['bloodType'] as String?,
  allergies: [for (final a in p['allergies'] as List) a as String],
  conditions: [for (final a in p['conditions'] as List) a as String],
  medications: [for (final a in p['medications'] as List) a as String],
);

AbnormalFlag _flag(String f) => switch (f) {
  'normal' => AbnormalFlag.normal,
  'low' => AbnormalFlag.low,
  'high' => AbnormalFlag.high,
  'critical' => AbnormalFlag.critical,
  _ => AbnormalFlag.unknown,
};

Future<Uint8List> _render(Map<String, dynamic> d) async {
  final arabic = d['language'] == 'ar';
  final issuedAt = _date(d['issuedAt']);
  final reference = d['reference'] as String;
  final patient = d['patient'] == null
      ? null
      : _identity(d['patient'] as Map<String, dynamic>);
  final clinician = d['clinician'] as Map<String, dynamic>?;
  final patientId = patient?.patientId ?? 'patient';
  switch (d['layout']) {
    case 'sickLeave':
      final s = d['sickLeave'] as Map<String, dynamic>;
      return sickLeavePdf(
        patient: patient!,
        certificate: SickLeaveCertificate(
          id: s['id'] as String,
          patientId: patientId,
          issuedByStaffId: 'staff',
          diagnosis: s['diagnosis'] as String,
          fromDate: _date(s['from']),
          toDate: _date(s['to']),
          issuedAt: issuedAt,
        ),
        issuingClinician: clinician!['name'] as String,
        clinicianLicence: clinician['licence'] as String?,
        verificationCode: reference,
        arabic: arabic,
      );
    case 'record':
    case 'radiology':
      final r = d['record'] as Map<String, dynamic>;
      final id = r['id'] as String;
      final record = MedicalRecord(
        id: id,
        patientId: patientId,
        recordType: r['recordType'] == 'imaging'
            ? RecordType.imaging
            : RecordType.labResult,
        title: r['title'] as String,
        occurredAt: _date(r['occurredAt']),
        createdAt: issuedAt,
        authorStaffId: 'staff',
        body: r['body'] as String?,
        sourceFacility: r['facility'] as String?,
        labValues: [
          for (final (i, v) in (r['labValues'] as List? ?? const []).indexed)
            LabValue(
              id: '$id-$i',
              recordId: id,
              analyte: (v as Map<String, dynamic>)['analyte'] as String,
              value: (v['value'] as num).toDouble(),
              unit: v['unit'] as String?,
              refLow: (v['refLow'] as num?)?.toDouble(),
              refHigh: (v['refHigh'] as num?)?.toDouble(),
              abnormalFlag: _flag(v['flag'] as String),
              verificationStatus: VerificationStatus.verified,
            ),
        ],
      );
      if (d['layout'] == 'radiology') {
        return radiologyReportPdf(
          patient: patient!,
          record: record,
          reportingClinician: clinician!['name'] as String,
          clinicianLicence: clinician['licence'] as String?,
          arabic: arabic,
        );
      }
      return recordSummaryPdf(
        patient: patient!,
        record: record,
        recordTypeLabel: r['typeLabel'] as String,
        authorName: clinician!['name'] as String,
        arabic: arabic,
      );
    case 'referral':
      final r = d['referral'] as Map<String, dynamic>;
      return referralLetterPdf(
        patient: patient!,
        destination: r['destination'] as String,
        reason: r['reason'] as String,
        referringClinic: clinician!['name'] as String,
        date: _date(r['date']),
        reference: r['recordId'] as String,
        clinicianLicence: clinician['licence'] as String?,
        urgency: r['urgency'] == 'urgent'
            ? ReferralUrgency.urgent
            : ReferralUrgency.routine,
        verificationCode: reference,
        arabic: arabic,
      );
    case 'visitSummary':
      final v = d['visit'] as Map<String, dynamic>;
      final start = _date(v['slotStart']);
      final appointmentId = v['appointmentId'] as String;
      final vitals = v['vitals'] as Map<String, dynamic>?;
      return visitSummaryPdf(
        patient: patient!,
        appointment: Appointment(
          id: appointmentId,
          patientId: patientId,
          staffId: 'staff',
          slotStart: start,
          slotEnd: start.add(const Duration(minutes: 20)),
          visitType: VisitType.urgentCare,
          status: AppointmentStatus.completed,
          bookedAt: start.subtract(const Duration(days: 1)),
          remindersSent: 1,
          reasonText: v['reason'] as String?,
          outcomeNote: v['outcome'] as String?,
        ),
        records: [
          MedicalRecord(
            id: v['noteId'] as String,
            patientId: patientId,
            recordType: RecordType.visitNote,
            title: arabic ? 'ملاحظة الزيارة' : 'Visit note',
            occurredAt: start,
            createdAt: start,
            authorStaffId: 'staff',
            appointmentId: appointmentId,
            body: v['note'] as String?,
          ),
        ],
        vitals: [
          if (vitals != null)
            Vitals(
              id: 'vit-${d['id']}',
              patientId: patientId,
              recordedAt: start,
              appointmentId: appointmentId,
              systolic: vitals['systolic'] as int?,
              diastolic: vitals['diastolic'] as int?,
              heartRate: vitals['heartRate'] as int?,
              tempC: (vitals['tempC'] as num?)?.toDouble(),
              weightKg: (vitals['weightKg'] as num?)?.toDouble(),
            ),
        ],
        medications: [
          for (final (i, m) in (v['medications'] as List).indexed)
            Medication(
              id: 'med-${d['id']}-$i',
              patientId: patientId,
              name: (m as Map<String, dynamic>)['name'] as String,
              startDate: start,
              isActive: true,
              appointmentId: appointmentId,
              dose: m['dose'] as String?,
              frequency: m['frequency'] as String?,
            ),
        ],
        clinicianName: clinician!['name'] as String,
        clinicianLicence: clinician['licence'] as String?,
        departmentName: v['department'] as String?,
        arabic: arabic,
      );
    default:
      final layout = d['visitLayout'] as Map<String, dynamic>?;
      return const IssuedSickLeavePdf().render(
        wording: d['wording'] as String,
        language: d['language'] as String,
        reference: reference,
        issuedAt: issuedAt,
        title: d['title'] as String,
        clinicName: d['clinicName'] as String,
        brandLogo: true,
        visitLayout: layout == null
            ? null
            : IssuedVisitLayout(
                patientName: layout['patientName'] as String,
                patientId: layout['patientId'] as String,
                issuerName: layout['issuerName'] as String,
                issuerLicence: layout['issuerLicence'] as String?,
                visitDate: _date(layout['visitDate']),
                sourceText: layout['sourceText'] as String,
              ),
      );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('render the verified demo documents', () async {
    const base = 'services/report_ai/verified_documents';
    final input =
        jsonDecode(File('$base/render-input.json').readAsStringSync())
            as Map<String, dynamic>;
    final out = Directory('$base/files')..createSync(recursive: true);
    for (final raw in input['documents'] as List) {
      final d = raw as Map<String, dynamic>;
      final bytes = await _render(d);
      expect(bytes, isNotEmpty, reason: d['id'] as String);
      File('${out.path}/${d['file']}').writeAsBytesSync(bytes);
    }
  });
}
