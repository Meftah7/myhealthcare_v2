library;

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

abstract final class BrandPdf {
  static const asset = 'assets/branding/myhealth-logo-pdf.png';

  static const snapshotMark = 'myhealth-logo-2026-10';

  static pw.ImageProvider? _cached;

  static Future<pw.ImageProvider?> logo() async {
    if (_cached != null) return _cached;
    try {
      final data = await rootBundle.load(asset);
      return _cached = pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  static pw.Widget lockup(
    pw.ImageProvider? logo,
    String name, {
    double size = 28,
    pw.TextStyle? style,
  }) => pw.Row(
    mainAxisSize: pw.MainAxisSize.min,
    crossAxisAlignment: pw.CrossAxisAlignment.center,
    children: [
      if (logo != null) ...[
        pw.Image(logo, width: size, height: size, fit: pw.BoxFit.contain),
        pw.SizedBox(width: 8),
      ],
      pw.Text(
        name,
        style:
            style ??
            const pw.TextStyle(
              fontSize: 15,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromInt(0xFF012D5E),
            ),
      ),
    ],
  );
}
