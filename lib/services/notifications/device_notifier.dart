library;

import 'device_notifier_stub.dart'
    if (dart.library.js_interop) 'device_notifier_web.dart'
    as platform;

enum AlertPermission { granted, denied, notRequested, unsupported }

abstract interface class DeviceNotifier {
  Future<AlertPermission> permission();

  Future<AlertPermission> requestPermission();

  Future<void> show({required String title, required String body});
}

DeviceNotifier platformDeviceNotifier() => platform.createDeviceNotifier();

class UnsupportedDeviceNotifier implements DeviceNotifier {
  const UnsupportedDeviceNotifier();

  @override
  Future<AlertPermission> permission() async => AlertPermission.unsupported;

  @override
  Future<AlertPermission> requestPermission() async =>
      AlertPermission.unsupported;

  @override
  Future<void> show({required String title, required String body}) =>
      throw UnsupportedError('Device alerts are not supported here.');
}
