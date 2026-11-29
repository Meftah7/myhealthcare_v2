import 'dart:js_interop';
import 'dart:typed_data';

@JS('myhealthReadScannedPages')
external JSPromise<JSArray<_ScannedPage>> _readPages(
  JSUint8Array bytes,
  JSArray<JSNumber> pages,
  JSString id,
  JSFunction progress,
);

@JS('myhealthCancelPdfOcr')
external void _cancel(JSString id);

extension type _ScannedPage(JSObject _) implements JSObject {
  external JSNumber get page;
  external JSString get text;
}

Future<Map<int, String>> readScannedPdfPages({
  required Uint8List bytes,
  required List<int> pages,
  required String id,
  required void Function(int page, int total) onProgress,
}) async {
  final cancel = id.toJS;
  final result =
      await _readPages(
        Uint8List.fromList(bytes).toJS,
        [for (final page in pages) page.toJS].toJS,
        cancel,
        ((JSNumber page, JSNumber total) => onProgress(
          page.toDartInt,
          total.toDartInt,
        )).toJS,
      ).toDart.timeout(
        const Duration(minutes: 3),
        onTimeout: () {
          cancelScannedPdfOcr(id);
          throw UnsupportedError('On-device OCR did not complete.');
        },
      );
  return {
    for (final item in result.toDart) item.page.toDartInt: item.text.toDart,
  };
}

void cancelScannedPdfOcr(String id) {
  try {
    _cancel(id.toJS);
  } on Object {
    // The web build can also run without the optional OCR assets.
  }
}
