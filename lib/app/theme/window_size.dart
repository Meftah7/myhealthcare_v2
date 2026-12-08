library;

import 'package:flutter/widgets.dart';

enum WindowSize {
  compact,

  medium,

  expanded,

  large;

  static WindowSize of(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return fromSize(width: size.width, shortestSide: size.shortestSide);
  }

  static WindowSize fromSize({required double width, double? shortestSide}) {
    final short = shortestSide ?? width;
    if (width < 600 || short < 600) return WindowSize.compact;
    if (width < 840) return WindowSize.medium;
    if (width < 1200) return WindowSize.expanded;
    return WindowSize.large;
  }

  static WindowSize fromWidth(double width) => fromSize(width: width);

  bool get isCompact => this == WindowSize.compact;
  bool get isMedium => this == WindowSize.medium;
  bool get isExpanded => this == WindowSize.expanded;
  bool get isLarge => this == WindowSize.large;

  bool get usesRail => this != WindowSize.compact;

  bool get usesPanes => this == WindowSize.expanded || this == WindowSize.large;

  double get gutter => this == WindowSize.compact ? 20 : 24;

  int get tileColumns => switch (this) {
    WindowSize.compact => 2,
    WindowSize.medium => 2,
    WindowSize.expanded => 3,
    WindowSize.large => 4,
  };
}
