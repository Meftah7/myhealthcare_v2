library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/theme.dart';
import 'readable_label.dart';

class ShellDrawerScope extends InheritedWidget {
  const ShellDrawerScope({
    required this.open,
    this.showMenu = true,
    required super.child,
    super.key,
  });

  final VoidCallback open;
  final bool showMenu;

  static ShellDrawerScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellDrawerScope>();

  @override
  bool updateShouldNotify(ShellDrawerScope oldWidget) =>
      showMenu != oldWidget.showMenu;
}

class ShellMenuButton extends StatelessWidget {
  const ShellMenuButton({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = ShellDrawerScope.maybeOf(context);
    if (scope == null || !scope.showMenu) return const SizedBox.shrink();
    return IconButton(
      icon: const Icon(Icons.menu),
      tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
      onPressed: scope.open,
    );
  }
}

class ReturnHomeScope extends InheritedWidget {
  const ReturnHomeScope({
    required this.onReturn,
    required super.child,
    super.key,
  });

  final VoidCallback onReturn;

  static ReturnHomeScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReturnHomeScope>();

  @override
  bool updateShouldNotify(ReturnHomeScope oldWidget) => false;
}

class ScrollToTopSignal extends InheritedNotifier<ValueNotifier<int>> {
  const ScrollToTopSignal({
    required ValueNotifier<int> super.notifier,
    required super.child,
    super.key,
  });

  static ValueNotifier<int>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ScrollToTopSignal>()?.notifier;
}

class AppScaffold extends StatefulWidget {
  const AppScaffold({
    this.title,
    this.titleWidget,
    this.actions,
    this.bottom,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.onRefresh,
    this.children,
    this.slivers,
    this.body,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.padding,
    this.maxContentWidth = Space.maxContentWidth,
    this.stagger = false,
    this.centerBody = true,
    this.hero = true,
    this.heroOverline,
    super.key,
  }) : assert(
         (children != null ? 1 : 0) +
                 (slivers != null ? 1 : 0) +
                 (body != null ? 1 : 0) ==
             1,
         'Supply exactly one of children, slivers or body.',
       );

  final String? title;

  final Widget? titleWidget;

  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final Widget? leading;
  final bool automaticallyImplyLeading;

  final Future<void> Function()? onRefresh;

  final List<Widget>? children;
  final List<Widget>? slivers;
  final Widget? body;

  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;

  final EdgeInsets? padding;

  final double maxContentWidth;

  final bool stagger;

  final bool centerBody;

  final bool hero;

  final String? heroOverline;

  @override
  State<AppScaffold> createState() => _AppScaffoldState();
}

class _AppScaffoldState extends State<AppScaffold> {
  final _controller = ScrollController();
  ValueNotifier<int>? _signal;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final signal = ScrollToTopSignal.maybeOf(context);
    if (identical(signal, _signal)) return;
    _signal?.removeListener(_scrollToTop);
    _signal = signal?..addListener(_scrollToTop);
  }

  @override
  void dispose() {
    _signal?.removeListener(_scrollToTop);
    _controller.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    if (!_controller.hasClients || _controller.offset <= 0) return;
    if (Motion.reduced(context)) {
      _controller.jumpTo(0);
      return;
    }
    _controller.animateTo(0, duration: Motion.slow, curve: Motion.standard);
  }

  @override
  Widget build(BuildContext context) {
    final returnHome = ReturnHomeScope.maybeOf(context);
    final canPop = Navigator.canPop(context);
    final Widget? leading =
        widget.leading ??
        (!widget.automaticallyImplyLeading || canPop
            ? null
            : returnHome != null
            ? BackButton(onPressed: returnHome.onReturn)
            : ShellDrawerScope.maybeOf(context) != null
            ? const ShellMenuButton()
            : null);
    final size = WindowSize.of(context);
    final hero = widget.hero && !(size.isExpanded || size.isLarge);
    final gutter = size.gutter;
    final pad =
        widget.padding ??
        EdgeInsets.fromLTRB(gutter, Space.md, gutter, Space.xxl);

    Widget content;
    if (widget.body != null) {
      content = widget.centerBody ? _capped(widget.body!) : widget.body!;
    } else {
      content = _capped(
        CustomScrollView(
          controller: _controller,
          physics: widget.onRefresh == null
              ? null
              : const AlwaysScrollableScrollPhysics(),
          slivers: _slivers(pad),
        ),
      );
    }

    if (widget.onRefresh != null && widget.body == null) {
      content = RefreshIndicator(onRefresh: widget.onRefresh!, child: content);
    }

    final hasAppBar =
        widget.title != null ||
        widget.titleWidget != null ||
        widget.actions != null ||
        widget.bottom != null ||
        leading != null;

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final patientLook = theme.extension<PatientPalette>();
    final headerBg = patientLook?.canvas ?? scheme.primaryContainer;
    final headerFg = patientLook?.text ?? scheme.onPrimaryContainer;
    final patientGeometry = Radii.cardOf(context) != Radii.card;
    final bandRadius = !patientGeometry
        ? const BorderRadius.vertical(bottom: Radius.circular(24))
        : null;
    Widget? title =
        widget.titleWidget ??
        (widget.title == null
            ? null
            : Text(
                widget.title!,
                softWrap: hero,
                maxLines: hero ? null : 1,
                overflow: hero ? TextOverflow.visible : TextOverflow.ellipsis,
                style: hero
                    ? theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: !patientGeometry
                            ? FontWeight.w600
                            : FontWeight.w700,
                        color: headerFg,
                      )
                    : widget.hero
                    ? theme.textTheme.headlineMedium
                    : null,
              ));
    if (hero && widget.heroOverline != null && title != null) {
      title = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.heroOverline!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          title,
        ],
      );
    }

    var toolbarHeight = 96.0;
    if (hero && widget.title != null) {
      final hasLeading =
          leading != null ||
          (widget.automaticallyImplyLeading && Navigator.canPop(context));
      final available = math.max(
        80.0,
        MediaQuery.sizeOf(context).width -
            gutter * 2 -
            (hasLeading ? 56 : 0) -
            ((widget.actions?.isNotEmpty ?? false) ? 160 : 0),
      );
      final painter = TextPainter(
        text: TextSpan(
          text: widget.title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: available);
      toolbarHeight = math.max(
        toolbarHeight,
        painter.height +
            40 +
            (widget.heroOverline == null
                ? 0
                : MediaQuery.textScalerOf(context).scale(24)),
      );
      painter.dispose();
    }

    var readableHeader = false;
    if (size.isCompact && hasAppBar) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      readableHeader =
          scale > 1.3 ||
          (MediaQuery.sizeOf(context).width < 360 &&
              (widget.actions?.isNotEmpty ?? false));
      if (widget.title != null) {
        final painter = TextPainter(
          text: TextSpan(
            text: widget.title,
            style: hero
                ? theme.textTheme.headlineSmall
                : theme.textTheme.titleLarge,
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final available =
            MediaQuery.sizeOf(context).width -
            gutter * 2 -
            ((widget.actions?.isNotEmpty ?? false) ? 160 : 0) -
            ((leading != null || Navigator.canPop(context)) ? 56 : 0);
        readableHeader =
            readableHeader || painter.minIntrinsicWidth > available;
        painter.dispose();
      }
    }
    if (readableHeader) {
      final heading =
          widget.titleWidget ??
          (widget.title == null
              ? null
              : ReadableLabel(
                  widget.title!,
                  style: hero
                      ? theme.textTheme.headlineSmall?.copyWith(
                          color: headerFg,
                          fontWeight: patientLook == null
                              ? null
                              : FontWeight.w700,
                        )
                      : theme.textTheme.titleLarge,
                ));
      return Scaffold(
        body: LayoutBuilder(
          builder: (context, constraints) => Column(
            children: [
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: hero ? headerBg : scheme.surface,
                  borderRadius: hero ? bandRadius : null,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight * .45,
                  ),
                  child: SingleChildScrollView(
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          gutter,
                          Space.xs,
                          gutter,
                          Space.md,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                if (leading != null)
                                  leading
                                else if (widget.automaticallyImplyLeading &&
                                    Navigator.canPop(context))
                                  const BackButton(),
                                Expanded(
                                  child: Wrap(
                                    alignment: WrapAlignment.end,
                                    children: widget.actions ?? const [],
                                  ),
                                ),
                              ],
                            ),
                            if (widget.heroOverline != null)
                              ReadableLabel(
                                widget.heroOverline!,
                                style: theme.textTheme.bodyMedium,
                              ),
                            if (heading != null)
                              Semantics(namesRoute: true, child: heading),
                            if (widget.bottom != null) widget.bottom!,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(child: content),
            ],
          ),
        ),
        floatingActionButton: widget.floatingActionButton,
        floatingActionButtonLocation: widget.floatingActionButtonLocation,
      );
    }

    return Scaffold(
      appBar: !hasAppBar
          ? null
          : hero
          ? AppBar(
              titleSpacing: gutter,
              toolbarHeight: toolbarHeight,
              backgroundColor: headerBg,
              surfaceTintColor: Colors.transparent,
              scrolledUnderElevation: 0,
              shape: bandRadius == null
                  ? null
                  : RoundedRectangleBorder(borderRadius: bandRadius),
              title: title,
              leading: leading,
              automaticallyImplyLeading: widget.automaticallyImplyLeading,
              actions: widget.actions,
              bottom: widget.bottom,
            )
          : AppBar(
              titleSpacing: gutter,
              title: title,
              leading: leading,
              automaticallyImplyLeading: widget.automaticallyImplyLeading,
              actions: widget.actions,
              bottom: widget.bottom,
            ),
      body: content,
      floatingActionButton: widget.floatingActionButton,
      floatingActionButtonLocation: widget.floatingActionButtonLocation,
    );
  }

  Widget _capped(Widget child) => Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: widget.maxContentWidth),
      child: child,
    ),
  );

  List<Widget> _slivers(EdgeInsets pad) {
    if (widget.slivers != null) {
      final horizontal = EdgeInsets.symmetric(horizontal: pad.left);
      return [
        SliverToBoxAdapter(child: SizedBox(height: pad.top)),
        for (final sliver in widget.slivers!)
          SliverPadding(padding: horizontal, sliver: sliver),
        SliverToBoxAdapter(child: SizedBox(height: pad.bottom)),
      ];
    }
    return [
      SliverPadding(
        padding: pad,
        sliver: SliverList.list(children: _staggered(widget.children!)),
      ),
    ];
  }

  List<Widget> _staggered(List<Widget> children) {
    if (!widget.stagger) return children;
    var index = 0;
    return [
      for (final child in children)
        if (child is SizedBox)
          child
        else
          AppEntrance(index: index++, child: child),
    ];
  }
}

const kBrandName = 'myhealth';

class AppLogo extends StatelessWidget {
  const AppLogo({
    this.height,
    this.semanticLabel,
    this.decorative = false,
    super.key,
  });

  final double? height;
  final String? semanticLabel;
  final bool decorative;

  static const asset = 'assets/branding/myhealth-logo.png';

  @override
  Widget build(BuildContext context) {
    final dimension = height ?? 36;
    final image = Image.asset(
      asset,
      width: dimension,
      height: dimension,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    );
    if (decorative) return ExcludeSemantics(child: image);
    return Semantics(
      image: true,
      label: semanticLabel ?? kBrandName,
      child: image,
    );
  }
}

class AppBrandLockup extends StatelessWidget {
  const AppBrandLockup({this.subtitle, super.key});

  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppLogo(height: 28, decorative: true),
        const SizedBox(width: Space.xs),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ReadableLabel(kBrandName, style: theme.textTheme.titleMedium),
              if (subtitle != null)
                ReadableLabel(
                  subtitle!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class PageGreeting extends StatelessWidget {
  const PageGreeting({
    required this.greeting,
    required this.overline,
    super.key,
  });

  final String greeting;
  final String overline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = WindowSize.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ReadableLabel(
          overline.toUpperCase(),
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: Space.xxs),
        ReadableLabel(
          greeting,
          style: size.isCompact
              ? theme.textTheme.headlineSmall
              : theme.textTheme.headlineMedium,
        ),
      ],
    );
  }
}
