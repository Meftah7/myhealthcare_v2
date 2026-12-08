library;

import 'package:uuid/uuid.dart';

const _uuid = Uuid();

String newId([String? prefix]) {
  final v = _uuid.v4();
  return prefix == null ? v : '${prefix}_$v';
}
