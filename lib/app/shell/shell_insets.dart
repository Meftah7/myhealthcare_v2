library;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

class ShellInsets extends InheritedWidget {
  const ShellInsets({
    required this.navigation,
    required super.child,
    super.key,
  });

  final EdgeInsets navigation;

  static EdgeInsets navigationOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellInsets>()?.navigation ??
      EdgeInsets.zero;

  @override
  bool updateShouldNotify(ShellInsets oldWidget) =>
      oldWidget.navigation != navigation;
}

class MeasureHeight extends SingleChildRenderObjectWidget {
  const MeasureHeight({required this.onHeight, super.child, super.key});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderMeasureHeight(onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderMeasureHeight renderObject,
  ) => renderObject.onHeight = onHeight;
}

class RenderMeasureHeight extends RenderProxyBox {
  RenderMeasureHeight(this.onHeight);

  ValueChanged<double> onHeight;
  double? _last;

  @override
  void performLayout() {
    super.performLayout();
    final h = size.height;
    if (h == _last) return;
    _last = h;
    SchedulerBinding.instance.addPostFrameCallback((_) => onHeight(h));
  }
}
