import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

String _url(Uint8List bytes) => web.URL.createObjectURL(
  web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'application/pdf')),
);

bool openPdfInBrowser(Uint8List bytes) {
  final opened = web.window.open(_url(bytes), '_blank');
  return opened != null;
}

bool downloadPdfInBrowser(Uint8List bytes, String filename) {
  final url = _url(bytes);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = filename;
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  Future<void>.delayed(
    const Duration(minutes: 1),
    () => web.URL.revokeObjectURL(url),
  );
  return true;
}
