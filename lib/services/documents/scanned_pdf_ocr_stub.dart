import 'dart:typed_data';

Future<Map<int, String>> readScannedPdfPages({
  required Uint8List bytes,
  required List<int> pages,
  required String id,
  required void Function(int page, int total) onProgress,
}) => Future.error(UnsupportedError('On-device OCR is unavailable.'));

void cancelScannedPdfOcr(String id) {}
