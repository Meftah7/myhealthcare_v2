library;

import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart';

Future<String?> decodeQrFromImage(Uint8List bytes) =>
    compute(decodeQrFromImageSync, bytes);

String? decodeQrFromImageSync(Uint8List bytes) {
  img.Image? image;
  try {
    image = img.decodeImage(bytes);
  } on Object {
    return null;
  }
  if (image == null) return null;
  if (image.width > 1200 || image.height > 1200) {
    image = image.width >= image.height
        ? img.copyResize(image, width: 1200)
        : img.copyResize(image, height: 1200);
  }
  final padded = img.Image(
    width: image.width + 40,
    height: image.height + 40,
    numChannels: 4,
  );
  img.fill(padded, color: img.ColorRgba8(255, 255, 255, 255));
  img.compositeImage(padded, image, dstX: 20, dstY: 20);

  final pixels = padded
      .convert(numChannels: 4)
      .getBytes(order: img.ChannelOrder.abgr)
      .buffer
      .asInt32List();
  final source = RGBLuminanceSource(padded.width, padded.height, pixels);
  for (final bitmap in [
    BinaryBitmap(HybridBinarizer(source)),
    BinaryBitmap(GlobalHistogramBinarizer(source)),
  ]) {
    try {
      return QRCodeReader().decode(bitmap).text;
    } on Object {}
  }
  return null;
}
