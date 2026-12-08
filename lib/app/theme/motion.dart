library;

import 'package:flutter/material.dart';

import '../../core/utils/format.dart';

abstract final class Motion {
  static const Duration fast = Duration(milliseconds: 120);

  static const Duration medium = Duration(milliseconds: 220);

  static const Duration slow = Duration(milliseconds: 260);

  static const Duration count = Duration(milliseconds: 520);

  static const Curve standard = Curves.easeOutCubic;

  static const Curve emphasized = Curves.easeOutBack;

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  static const double pressedScale = 0.97;

  static const double riseDistance = 8;

  static const Duration staggerStep = Duration(milliseconds: 40);

  static const int staggerCap = 6;
}

class Pressable extends StatefulWidget {
  const Pressable({
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = Motion.pressedScale,
    this.borderRadius,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final BorderRadius? borderRadius;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  bool _hover = false;

  void _setDown(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  void _setHover(bool v) {
    if (_hover != v) setState(() => _hover = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final reduce = Motion.reduced(context);

    final scale = !enabled || reduce
        ? 1.0
        : _down
        ? widget.scale
        : _hover
        ? 1.005
        : 1.0;

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: enabled ? (_) => _setHover(true) : null,
      onExit: enabled ? (_) => _setHover(false) : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onTapDown: enabled && !reduce ? (_) => _setDown(true) : null,
        onTapUp: enabled && !reduce ? (_) => _setDown(false) : null,
        onTapCancel: enabled && !reduce ? () => _setDown(false) : null,
        child: AnimatedScale(
          scale: scale,
          duration: Motion.fast,
          curve: Motion.standard,
          child: widget.child,
        ),
      ),
    );
  }
}

class AppEntrance extends StatelessWidget {
  const AppEntrance({
    required this.child,
    this.index = 0,
    this.rise = Motion.riseDistance,
    this.duration = Motion.medium,
    super.key,
  });

  final Widget child;

  final int index;

  final double rise;

  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context)) return child;

    final steps = index.clamp(0, Motion.staggerCap);
    final delay = Motion.staggerStep * steps;
    final total = duration + delay;
    final start = delay.inMicroseconds / total.inMicroseconds;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: Motion.standard),
      builder: (context, t, child) {
        return Opacity(
          opacity: t,
          child: rise == 0
              ? child
              : Transform.translate(
                  offset: Offset(0, rise * (1 - t)),
                  child: child,
                ),
        );
      },
      child: child,
    );
  }
}

class AppReveal extends StatelessWidget {
  const AppReveal({
    required this.child,
    this.duration = Motion.medium,
    this.alignment = Alignment.topCenter,
    this.animateSize = true,
    super.key,
  });

  final Widget child;
  final Duration duration;
  final Alignment alignment;

  final bool animateSize;

  @override
  Widget build(BuildContext context) {
    final reduce = Motion.reduced(context);
    final switcher = AnimatedSwitcher(
      duration: reduce ? Duration.zero : duration,
      switchInCurve: Motion.standard,
      switchOutCurve: Motion.standard,
      layoutBuilder: (current, previous) =>
          Stack(alignment: alignment, children: [...previous, ?current]),
      child: child,
    );
    if (!animateSize || reduce) return switcher;
    return AnimatedSize(
      duration: duration,
      curve: Motion.standard,
      alignment: alignment,
      child: switcher,
    );
  }
}

class AppCountUp extends StatelessWidget {
  const AppCountUp(
    this.value, {
    this.style,
    this.fractionDigits = 0,
    this.prefix = '',
    this.suffix = '',
    this.textAlign,
    this.semanticsLabel,
    super.key,
  });

  final num value;
  final TextStyle? style;
  final int fractionDigits;
  final String prefix;
  final String suffix;
  final TextAlign? textAlign;
  final String? semanticsLabel;

  String _format(num v) =>
      localizeDigits('$prefix${v.toStringAsFixed(fractionDigits)}$suffix');

  @override
  Widget build(BuildContext context) {
    final resolved = (style ?? DefaultTextStyle.of(context).style).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    if (Motion.reduced(context)) {
      return Text(
        _format(value),
        style: resolved,
        textAlign: textAlign,
        semanticsLabel: semanticsLabel,
      );
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: Motion.count,
      curve: Motion.standard,
      builder: (context, v, _) => Text(
        _format(v),
        style: resolved,
        textAlign: textAlign,
        semanticsLabel: semanticsLabel ?? _format(value),
      ),
    );
  }
}

class AppPageTransitions extends PageTransitionsBuilder {
  const AppPageTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final reduce = Motion.reduced(context);

    final incoming = CurvedAnimation(
      parent: animation,
      curve: Motion.standard,
      reverseCurve: Motion.standard.flipped,
    );

    if (reduce) return FadeTransition(opacity: incoming, child: child);

    final outgoing = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Motion.standard,
      reverseCurve: Motion.standard.flipped,
    );

    return AnimatedBuilder(
      animation: outgoing,
      builder: (context, inner) {
        final t = outgoing.value;
        return Opacity(
          opacity: 1 - (t * 0.4),
          child: Transform.scale(scale: 1 - (t * 0.02), child: inner),
        );
      },
      child: FadeTransition(
        opacity: incoming,
        child: AnimatedBuilder(
          animation: incoming,
          builder: (context, inner) => Transform.scale(
            scale: 0.98 + (incoming.value * 0.02),
            child: inner,
          ),
          child: child,
        ),
      ),
    );
  }
}

Widget sharedAxisTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child, {
  double distance = 24,
}) {
  final curved = CurvedAnimation(
    parent: animation,
    curve: Motion.standard,
    reverseCurve: Motion.standard.flipped,
  );
  if (Motion.reduced(context)) {
    return FadeTransition(opacity: curved, child: child);
  }
  return FadeTransition(
    opacity: curved,
    child: AnimatedBuilder(
      animation: curved,
      builder: (context, inner) => Transform.translate(
        offset: Offset(distance * (1 - curved.value), 0),
        child: inner,
      ),
      child: child,
    ),
  );
}

class SharedAxisSwitcher extends StatelessWidget {
  const SharedAxisSwitcher({
    required this.child,
    this.duration = Motion.medium,
    this.reverse = false,
    super.key,
  });

  final Widget child;
  final Duration duration;

  final bool reverse;

  @override
  Widget build(BuildContext context) {
    final distance = reverse ? -24.0 : 24.0;
    return AnimatedSwitcher(
      duration: Motion.reduced(context) ? Duration.zero : duration,
      switchInCurve: Motion.standard,
      switchOutCurve: Motion.standard,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, ?current],
      ),
      transitionBuilder: (child, animation) => sharedAxisTransition(
        context,
        animation,
        kAlwaysDismissedAnimation,
        child,
        distance: distance,
      ),
      child: child,
    );
  }
}
