// Renders the FICTIONAL demo documents of the MyHealth AI verified-document
// registry with the app's own issued-document renderer, so their layout,
// letterhead, reference footer and QR are exactly what MyHealth prints.
//
//   node tools/verified_documents.mjs prepare
//   flutter test tool/verified_documents/render_test.dart
//   node tools/verified_documents.mjs seal
//
// Not part of the normal test suite (it lives under tool/).

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:myhealthcare/services/pdf/issued_sick_leave_pdf.dart';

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
      final layout = d['visitLayout'] as Map<String, dynamic>?;
      final bytes = await const IssuedSickLeavePdf().render(
        wording: d['wording'] as String,
        language: d['language'] as String,
        reference: d['reference'] as String,
        issuedAt: DateTime.parse(d['issuedAt'] as String),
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
                visitDate: DateTime.parse(layout['visitDate'] as String),
                sourceText: layout['sourceText'] as String,
              ),
      );
      expect(bytes, isNotEmpty);
      File('${out.path}/${d['file']}').writeAsBytesSync(bytes);
    }
  });
}
