library;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

class PointerInput extends StatefulWidget {
  const PointerInput({required this.child, super.key});

  final Widget child;

  static bool usesMouse(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_PointerInputScope>()
          ?.usesMouse ??
      platformDefault;

  static bool get platformDefault => switch (defaultTargetPlatform) {
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.fuchsia => false,
    TargetPlatform.windows ||
    TargetPlatform.macOS ||
    TargetPlatform.linux => true,
  };

  @override
  State<PointerInput> createState() => _PointerInputState();
}

class _PointerInputState extends State<PointerInput> {
  late bool _usesMouse = PointerInput.platformDefault;

  void _saw(PointerDeviceKind kind) {
    final mouse =
        kind == PointerDeviceKind.mouse || kind == PointerDeviceKind.trackpad;
    if (mouse != _usesMouse) setState(() => _usesMouse = mouse);
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (e) => _saw(e.kind),
    onPointerHover: (e) => _saw(e.kind),
    onPointerSignal: (e) => _saw(e.kind),
    onPointerPanZoomStart: (_) => _saw(PointerDeviceKind.trackpad),
    child: _PointerInputScope(usesMouse: _usesMouse, child: widget.child),
  );
}

class _PointerInputScope extends InheritedWidget {
  const _PointerInputScope({required this.usesMouse, required super.child});

  final bool usesMouse;

  @override
  bool updateShouldNotify(_PointerInputScope oldWidget) =>
      oldWidget.usesMouse != usesMouse;
}
