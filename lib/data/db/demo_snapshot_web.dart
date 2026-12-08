import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<Uint8List?> loadDemoSnapshot() async {
  try {
    final response = await web.window.fetch('demo_seed.sqlite'.toJS).toDart;
    if (!response.ok) return null;
    final buffer = await response.arrayBuffer().toDart;
    final bytes = buffer.toDart.asUint8List();
    const header = 'SQLite format 3';
    if (bytes.length < 100 ||
        String.fromCharCodes(bytes.sublist(0, header.length)) != header) {
      return null;
    }
    return bytes;
  } on Object {
    return null;
  }
}
