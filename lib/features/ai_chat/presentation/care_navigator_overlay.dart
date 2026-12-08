library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shell/shell_insets.dart';
import '../../../app/theme/theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/application/session.dart';
import '../application/care_navigator.dart';
import 'care_navigator_mascot.dart';
import 'care_navigator_panel.dart';

class CareNavigatorOverlay extends ConsumerWidget {
  const CareNavigatorOverlay({this.hidden = false, super.key});

  final bool hidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (hidden || user == null || !user.isActive) {
      return const SizedBox.shrink();
    }

    final view = ref.watch(careNavigatorViewProvider);
    void setView(CareNavView v) =>
        ref.read(careNavigatorViewProvider.notifier).state = v;
    final panelScaleOrigin = AlignmentDirectional.bottomEnd.resolve(
      Directionality.of(context),
    );

    return Positioned.fill(
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              ignoring: view != CareNavView.panel,
              child: GestureDetector(
                onTap: () => setView(CareNavView.fab),
                child: AnimatedContainer(
                  duration: Motion.medium,
                  color: Colors.black.withValues(
                    alpha: view == CareNavView.panel ? 0.4 : 0,
                  ),
                ),
              ),
            ),
          ),

          Positioned.fill(
            child: IgnorePointer(
              ignoring: view != CareNavView.panel,
              child: AnimatedSwitcher(
                duration: Motion.medium,
                switchInCurve: Motion.emphasized,
                switchOutCurve: Motion.standard,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.9, end: 1).animate(anim),
                    alignment: panelScaleOrigin,
                    child: child,
                  ),
                ),
                child: view == CareNavView.panel
                    ? const _PanelHost(key: ValueKey('panel'))
                    : const SizedBox.shrink(key: ValueKey('empty')),
              ),
            ),
          ),

          Positioned.fill(
            child: _Launcher(
              view: view,
              onOpen: () => setView(CareNavView.panel),
              onDock: () async {
                await ref
                    .read(careNavPlacementProvider.notifier)
                    .settle(snapToSide: true);
                setView(CareNavView.edge);
              },
              onRestore: () => setView(CareNavView.fab),
            ),
          ),
        ],
      ),
    );
  }
}

class _PanelHost extends StatelessWidget {
  const _PanelHost({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 520;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: AnimatedPadding(
        duration: Motion.medium,
        curve: Motion.standard,
        padding: EdgeInsets.only(bottom: keyboardInset),
        child: Align(
          alignment: compact
              ? Alignment.bottomCenter
              : AlignmentDirectional.bottomEnd,
          child: Padding(
            padding: EdgeInsets.all(compact ? 8 : 20),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 420,
                maxHeight:
                    (size.height - keyboardInset) * (compact ? 0.8 : 0.72),
              ),
              child: const CareNavigatorPanel(),
            ),
          ),
        ),
      ),
    );
  }
}

const double _fabBox = 104;
const double _fabCircle = 56;
const double _mascotHeight = _fabCircle * CareNavigatorAvatar.mascotShare;
const double _headHeight = 68;
const double _edgeMargin = 6;

const Duration _dockDuration = Duration(milliseconds: 300);

class _Geometry {
  factory _Geometry.of(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final nav = ShellInsets.navigationOf(context);
    final page = Rect.fromLTRB(
      math.max(pad.left, nav.left),
      pad.top,
      size.width - math.max(pad.right, nav.right),
      size.height - math.max(pad.bottom, nav.bottom),
    );
    const inset = _edgeMargin + _fabBox / 2;
    final left = page.left + inset;
    final top = page.top + inset;
    return _Geometry._(
      page: page,
      free: Rect.fromLTRB(
        left,
        top,
        math.max(left, page.right - inset),
        math.max(top, page.bottom - inset),
      ),
    );
  }

  const _Geometry._({required this.page, required this.free});

  final Rect page;

  final Rect free;

  Offset centreOf(CareNavPlacement p) =>
      Offset(free.left + p.dx * free.width, free.top + p.dy * free.height);

  Offset fractionOf(Offset c) => Offset(
    free.width <= 0 ? 1 : ((c.dx - free.left) / free.width).clamp(0.0, 1.0),
    free.height <= 0 ? 1 : ((c.dy - free.top) / free.height).clamp(0.0, 1.0),
  );

  double get leftEdge => page.left;
  double get rightEdge => page.right;
}

class _Launcher extends StatefulWidget {
  const _Launcher({
    required this.view,
    required this.onOpen,
    required this.onDock,
    required this.onRestore,
  });

  final CareNavView view;
  final VoidCallback onOpen;
  final VoidCallback onDock;
  final VoidCallback onRestore;

  @override
  State<_Launcher> createState() => _LauncherState();
}

class _LauncherState extends State<_Launcher>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dock;

  @override
  void initState() {
    super.initState();
    _dock = AnimationController(
      vsync: this,
      duration: _dockDuration,
      value: widget.view == CareNavView.edge ? 1 : 0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dpr = MediaQuery.devicePixelRatioOf(context);
    for (final (art, height) in [
      (mascotFullBody, _mascotHeight),
      (mascotHeadLeft, _headHeight),
      (mascotHeadRight, _headHeight),
    ]) {
      unawaited(precacheImage(art.provider(height, dpr), context));
    }
  }

  @override
  void didUpdateWidget(_Launcher old) {
    super.didUpdateWidget(old);
    if (old.view == widget.view || widget.view == CareNavView.panel) return;
    final target = widget.view == CareNavView.edge ? 1.0 : 0.0;
    if (old.view == CareNavView.panel || Motion.reduced(context)) {
      _dock.value = target;
    } else {
      unawaited(_dock.animateTo(target));
    }
  }

  @override
  void dispose() {
    _dock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.view == CareNavView.panel) return const SizedBox.shrink();
    final reduce = Motion.reduced(context);
    return AnimatedBuilder(
      animation: _dock,
      builder: (context, _) {
        final t = _dock.value;
        final fabOut = Curves.easeInCubic.transform(
          const Interval(0, 0.6).transform(t),
        );
        final headIn = Motion.standard.transform(
          const Interval(0.4, 1).transform(t),
        );
        return Stack(
          children: [
            if (fabOut < 1)
              _FloatingButton(
                key: const ValueKey('floating'),
                interactive: widget.view == CareNavView.fab,
                exit: fabOut,
                slide: !reduce,
                onOpen: widget.onOpen,
                onDock: widget.onDock,
              ),
            if (headIn > 0)
              _DockedHead(
                key: const ValueKey('docked'),
                interactive: widget.view == CareNavView.edge,
                enter: headIn,
                slide: !reduce,
                onRestore: widget.onRestore,
              ),
          ],
        );
      },
    );
  }
}

class _FloatingButton extends ConsumerStatefulWidget {
  const _FloatingButton({
    required this.interactive,
    required this.exit,
    required this.slide,
    required this.onOpen,
    required this.onDock,
    super.key,
  });

  final bool interactive;

  final double exit;

  final bool slide;

  final VoidCallback onOpen;
  final VoidCallback onDock;

  @override
  ConsumerState<_FloatingButton> createState() => _FloatingButtonState();
}

class _FloatingButtonState extends ConsumerState<_FloatingButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    unawaited(_pulse.repeat(count: 3));
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context)!;
    final reduce = Motion.reduced(context);
    final geo = _Geometry.of(context);
    final placement = ref.watch(careNavPlacementProvider);
    final placer = ref.read(careNavPlacementProvider.notifier);
    final centre = geo.centreOf(placement);

    final edgeX = placement.onRight ? geo.rightEdge : geo.leftEdge;
    final travel = widget.slide ? (edgeX - centre.dx) * widget.exit : 0.0;

    return AnimatedPositioned(
      duration: _dragging ? Duration.zero : Motion.medium,
      curve: Motion.standard,
      left: centre.dx - _fabBox / 2,
      top: centre.dy - _fabBox / 2,
      child: IgnorePointer(
        ignoring: !widget.interactive,
        child: Transform.translate(
          offset: Offset(travel, 0),
          child: Opacity(
            opacity: 1 - widget.exit,
            child: GestureDetector(
              onPanStart: (_) => setState(() => _dragging = true),
              onPanUpdate: (d) {
                final now = geo.centreOf(ref.read(careNavPlacementProvider));
                final next = geo.fractionOf(now + d.delta);
                placer.drag(dx: next.dx, dy: next.dy);
              },
              onPanEnd: (_) {
                setState(() => _dragging = false);
                unawaited(placer.settle(snapToSide: true));
              },
              child: SizedBox(
                width: _fabBox,
                height: _fabBox,
                child: Stack(
                  children: [
                    Center(
                      child: SizedBox(
                        width: _fabCircle,
                        height: _fabCircle,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            if (!reduce && !_dragging && widget.exit == 0)
                              RepaintBoundary(
                                child: AnimatedBuilder(
                                  animation: _pulse,
                                  builder: (context, _) {
                                    final p = Curves.easeOut.transform(
                                      _pulse.value,
                                    );
                                    return Container(
                                      width: _fabCircle + 20 * p,
                                      height: _fabCircle + 20 * p,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: scheme.primary.withValues(
                                          alpha: 0.25 * (1 - p),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            Semantics(
                              button: true,
                              label: t.openCareNavigator,
                              excludeSemantics: true,
                              child: GestureDetector(
                                onTap: widget.onOpen,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    boxShadow: Shadows.glow(scheme.primary),
                                  ),
                                  child: const CareNavigatorAvatar(
                                    key: ValueKey('care-nav-fab'),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    Positioned(
                      right: 0,
                      top: 0,
                      child: Semantics(
                        button: true,
                        label: t.hideCareNavigator,
                        excludeSemantics: true,
                        child: GestureDetector(
                          key: const ValueKey('care-nav-dock'),
                          behavior: HitTestBehavior.opaque,
                          onTap: widget.onDock,
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: Center(
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: Shadows.clay(scheme),
                                ),
                                child: Icon(
                                  Icons.close,
                                  size: 13,
                                  color: Colors.blueGrey.shade800,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockedHead extends ConsumerStatefulWidget {
  const _DockedHead({
    required this.interactive,
    required this.enter,
    required this.slide,
    required this.onRestore,
    super.key,
  });

  final bool interactive;

  final double enter;

  final bool slide;

  final VoidCallback onRestore;

  @override
  ConsumerState<_DockedHead> createState() => _DockedHeadState();
}

class _DockedHeadState extends ConsumerState<_DockedHead> {
  double? _dragX;

  late _Geometry _geo;

  static double _widthOf(MascotArt art) => _headHeight * art.aspect;

  double _left(bool onRight) {
    final rest = onRight
        ? _geo.rightEdge - _widthOf(mascotHeadRight)
        : _geo.leftEdge;
    final drag = _dragX;
    if (drag == null) return rest;
    return (rest + drag).clamp(
      _geo.leftEdge,
      math.max(_geo.leftEdge, _geo.rightEdge - _widthOf(mascotHeadRight)),
    );
  }

  bool _facesFromRight(bool onRight) => _dragX == null
      ? onRight
      : _left(onRight) + _widthOf(mascotHeadRight) / 2 > _geo.page.center.dx;

  void _endDrag() {
    final placer = ref.read(careNavPlacementProvider.notifier);
    final right = _facesFromRight(ref.read(careNavPlacementProvider).onRight);
    setState(() => _dragX = null);
    placer.drag(dx: right ? 1 : 0);
    unawaited(placer.settle(snapToSide: true));
  }

  @override
  Widget build(BuildContext context) {
    final geo = _geo = _Geometry.of(context);
    final placement = ref.watch(careNavPlacementProvider);
    final onRight = placement.onRight;

    final centre = geo.centreOf(placement);
    final dragging = _dragX != null;
    final left = _left(onRight);
    final facesFromRight = _facesFromRight(onRight);
    final art = facesFromRight ? mascotHeadRight : mascotHeadLeft;
    final width = _widthOf(art);

    final hidden = facesFromRight ? width : -width;
    final slide = widget.slide ? hidden * (1 - widget.enter) : 0.0;

    return AnimatedPositioned(
      duration: dragging ? Duration.zero : Motion.medium,
      curve: Motion.standard,
      left: left,
      top: centre.dy - _headHeight / 2,
      child: IgnorePointer(
        ignoring: !widget.interactive,
        child: Transform.translate(
          offset: Offset(slide, 0),
          child: Opacity(
            opacity: widget.slide ? 1 : widget.enter,
            child: Semantics(
              button: true,
              label: AppLocalizations.of(context)!.showCareNavigator,
              excludeSemantics: true,
              child: GestureDetector(
                key: const ValueKey('care-nav-head'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onRestore,
                onPanStart: (_) => setState(() => _dragX = 0),
                onPanUpdate: (d) {
                  setState(() => _dragX = (_dragX ?? 0) + d.delta.dx);
                  final now = _geo.centreOf(ref.read(careNavPlacementProvider));
                  ref
                      .read(careNavPlacementProvider.notifier)
                      .drag(
                        dy: _geo.fractionOf(now + Offset(0, d.delta.dy)).dy,
                      );
                },
                onPanEnd: (_) => _endDrag(),
                onPanCancel: () {
                  if (_dragX != null) _endDrag();
                },
                child: MascotImage(art, height: _headHeight),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
