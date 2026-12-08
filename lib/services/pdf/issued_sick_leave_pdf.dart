import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
// ignore: implementation_imports
import 'package:pdf/src/pdf/font/arabic.dart' as arabic;
import 'package:pdf/widgets.dart' as pw;

import 'brand_pdf.dart';
import 'reports.dart';

class IssuedVisitLayout {
  const IssuedVisitLayout({
    required this.patientName,
    required this.patientId,
    required this.issuerName,
    required this.sourceText,
    this.issuerLicence,
    this.visitDate,
  });

  final String patientName;
  final String patientId;
  final String issuerName;
  final String? issuerLicence;
  final DateTime? visitDate;
  final String sourceText;
}

abstract interface class IssuedSickLeaveRenderer {
  Future<Uint8List> render({
    required String wording,
    required String language,
    required String reference,
    required DateTime issuedAt,
    bool draft = false,
    String title = 'Sick leave',
    String clinicName = 'myhealth',
    String? verificationUrl,

    bool brandLogo = false,

    IssuedVisitLayout? visitLayout,
  });
}

class IssuedSickLeavePdf implements IssuedSickLeaveRenderer {
  const IssuedSickLeavePdf();

  @override
  Future<Uint8List> render({
    required String wording,
    required String language,
    required String reference,
    required DateTime issuedAt,
    bool draft = false,
    String title = 'Sick leave',
    String clinicName = 'myhealth',
    String? verificationUrl,
    bool brandLogo = false,
    IssuedVisitLayout? visitLayout,
  }) async {
    if (visitLayout != null && !draft) {
      return issuedVisitReportPdf(
        title: title,
        patientName: visitLayout.patientName,
        patientId: visitLayout.patientId,
        issuerName: visitLayout.issuerName,
        issuerLicence: visitLayout.issuerLicence,
        issuedAt: issuedAt,
        visitDate: visitLayout.visitDate,
        sourceText: visitLayout.sourceText,
        verificationCode: reference,
        verificationUrl: verificationUrl,
        arabic: language == 'ar',
      );
    }
    final logo = brandLogo ? await BrandPdf.logo() : null;
    final latin = pw.Font.ttf(
      await rootBundle.load('assets/fonts/static/Inter-Regular.ttf'),
    );
    final arabic = pw.Font.ttf(
      await rootBundle.load('assets/fonts/NotoNaskhArabic.ttf'),
    );
    final rtl = language == 'ar';
    String text(String value) => rtl ? value : _shapeArabicRuns(value);
    final theme = pw.ThemeData.withFont(
      base: rtl ? arabic : latin,
      bold: rtl ? arabic : latin,
      italic: rtl ? arabic : latin,
      boldItalic: rtl ? arabic : latin,
      fontFallback: [arabic, latin],
    );
    final document = pw.Document(
      title: title,
      author: clinicName,
      subject: reference,
      creator: 'myhealth',
      theme: theme,
    );
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: theme,
        margin: const pw.EdgeInsets.all(40),
        textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            BrandPdf.lockup(
              logo,
              text(clinicName),
              size: 32,
              style: const pw.TextStyle(fontSize: 20),
            ),
            pw.Divider(),
            pw.Text(text(title), style: const pw.TextStyle(fontSize: 16)),
            if (draft)
              pw.Text(
                text('DRAFT / مسودة'),
                style: const pw.TextStyle(fontSize: 24, color: PdfColors.grey),
              ),
            pw.SizedBox(height: 12),
          ],
        ),
        footer: (context) => pw.Text(
          '$reference • ${issuedAt.toIso8601String()} • ${context.pageNumber}',
          textDirection: pw.TextDirection.ltr,
          style: const pw.TextStyle(fontSize: 8),
        ),
        build: (_) => [
          pw.SizedBox(height: 24),
          for (final paragraph in wording.split('\n')) ...[
            pw.Text(
              text(paragraph),
              overflow: pw.TextOverflow.span,
              style: const pw.TextStyle(fontSize: 13, lineSpacing: 5),
            ),
            pw.SizedBox(height: 12),
          ],
          if (!draft)
            pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: verificationUrl ?? reference,
              drawText: false,
              textStyle: pw.TextStyle(font: latin, fontFallback: [latin]),
              width: 64,
              height: 64,
            ),
        ],
      ),
    );
    return document.save();
  }
}

final _arabicRun = RegExp(
  r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]+'
  r'(?:\s+[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]+)*',
);

String _shapeArabicRuns(String value) =>
    value.replaceAllMapped(_arabicRun, (m) => arabic.convert(m[0]!));
