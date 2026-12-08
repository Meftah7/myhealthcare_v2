library;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AiKeyStore {
  AiKeyStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _key = 'ai.apiKey';

  Future<String?> read() async {
    String? stored;
    try {
      stored = await _storage.read(key: _key);
    } catch (_) {
      stored = null;
    }
    if (stored != null && stored.isNotEmpty) return stored;
    return null;
  }

  Future<bool> hasKey() async => (await read())?.isNotEmpty ?? false;

  Future<void> write(String key) =>
      _storage.write(key: _key, value: key.trim());

  Future<void> clear() => _storage.delete(key: _key);
}
