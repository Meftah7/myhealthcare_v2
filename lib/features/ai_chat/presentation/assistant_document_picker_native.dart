import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../../../services/documents/document_text.dart';

Future<({String name, int? size, Future<Uint8List> Function() readBytes})?>
pickAssistantDocument() async {
  final mobile =
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  final file = await FilePicker.pickFile(
    type: mobile ? FileType.any : FileType.custom,
    allowedExtensions: mobile ? null : DocumentFormat.pickerExtensions,
  );
  if (file == null) return null;
  return (
    name: file.name,
    size: file.lengthSync(),
    readBytes: () => readBoundedDocumentBytes(file.readAsByteStream()),
  );
}
