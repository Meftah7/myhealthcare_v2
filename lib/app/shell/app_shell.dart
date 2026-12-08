library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/presentation/app_scaffold.dart';
import '../../core/presentation/readable_label.dart';
import '../../core/ui/patient/patient_components.dart';
import '../../l10n/app_localizations.dart';
import '../theme/theme.dart';
import 'shell_insets.dart';

class AppDestination {
  const AppDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.badge,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;

  final String? badge;

  String get semanticLabel => badge == null ? label : '$label, $badge';
}

class AppShell extends StatefulWidget {
  const AppShell({
    required this.navigationShell,
    required this.destinations,
    this.overlay,
    this.contextHeader,
    this.compactLeadingCount,
    this.keepCompactSectionsVisible = false,
    this.selectedDestinationFor,
    this.resetBranchesOnSelect = const {},
    this.compactBarBuilder,
    this.drawer,
    this.sidebarExtras,
    super.key,
  });

  final StatefulNavigationShell navigationShell;

  final Widget? drawer;

  final Widget? sidebarExtras;

  final int Function(int branchIndex)? selectedDestinationFor;
  final Set<int> resetBranchesOnSelect;

  final Widget Function(
    BuildContext context,
    int selected,
    ValueChanged<int> onSelected,
  )?
  compactBarBuilder;
  final List<AppDestination> destinations;

  final Widget? overlay;

  final Widget? contextHeader;
  final int? compactLeadingCount;
  final bool keepCompactSectionsVisible;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _scrollToTop = ValueNotifier<int>(0);
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _drawerOpen = false;

  final _bottomBarHeight = ValueNotifier<double>(0);
  bool _hasBottomBar = false;
  double _sideNavWidth = 0;

  @override
  void dispose() {
    _scrollToTop.dispose();
    _bottomBarHeight.dispose();
    super.dispose();
  }

  void _go(int index) {
    final reselected = index == widget.navigationShell.currentIndex;
    widget.navigationShell.goBranch(
      index,
      initialLocation:
          reselected || widget.resetBranchesOnSelect.contains(index),
    );
    if (reselected) _scrollToTop.value++;
  }

  void _drawerChanged(bool open) {
    if (open != _drawerOpen) setState(() => _drawerOpen = open);
  }

  @override
  Widget build(BuildContext context) {
    _hasBottomBar = false;
    _sideNavWidth = 0;
    final scaffold = _content(context);
    if (widget.overlay == null) return scaffold;
    final hasBar = _hasBottomBar;
    final navOnLeft = Directionality.of(context) == TextDirection.ltr;
    final side = _sideNavWidth;
    return Stack(
      children: [
        scaffold,
        if (!_drawerOpen)
          ValueListenableBuilder<double>(
            valueListenable: _bottomBarHeight,
            builder: (context, height, overlay) => ShellInsets(
              navigation: EdgeInsets.only(
                left: navOnLeft ? side : 0,
                right: navOnLeft ? 0 : side,
                bottom: hasBar ? height : 0,
              ),
              child: overlay!,
            ),
            child: widget.overlay,
          ),
      ],
    );
  }

  Widget _bottomBar(Widget bar) {
    _hasBottomBar = true;
    return MeasureHeight(
      onHeight: (h) {
        if (mounted) _bottomBarHeight.value = h;
      },
      child: bar,
    );
  }

  Widget _layout(Widget body, [Widget? navigation]) => Row(
    children: [
      SizedBox(width: _sideNavWidth, child: navigation),
      Expanded(child: body),
    ],
  );

  Widget _content(BuildContext context) {
    final size = WindowSize.of(context);
    final branch = widget.navigationShell.currentIndex;
    final current = widget.selectedDestinationFor?.call(branch) ?? branch;
    final extended =
        size.isExpanded ||
        size.isLarge ||
        (size.isMedium &&
            MediaQuery.textScalerOf(context).scale(13) / 13 > 1.3);

    Widget body = ScrollToTopSignal(
      notifier: _scrollToTop,
      child: widget.navigationShell,
    );
    if (widget.drawer != null) {
      body = ShellDrawerScope(
        open: () => _scaffoldKey.currentState?.openDrawer(),
        showMenu: size.isCompact,
        child: body,
      );
    }
    if (widget.contextHeader != null) {
      body = Column(
        children: [
          widget.contextHeader!,
          Expanded(child: body),
        ],
      );
    }

    if (size.isCompact && widget.compactBarBuilder != null) {
      return Scaffold(
        key: _scaffoldKey,
        drawer: widget.drawer,
        onDrawerChanged: _drawerChanged,
        body: _layout(body),
        bottomNavigationBar: _bottomBar(
          widget.compactBarBuilder!(context, current, _go),
        ),
      );
    }

    if (size.isCompact) {
      final leading = widget.compactLeadingCount;
      final compact = leading == null
          ? widget.destinations
          : [
              ...widget.destinations.take(leading),
              AppDestination(
                icon: Icons.more_horiz,
                selectedIcon: Icons.more_horiz,
                label: Localizations.localeOf(context).languageCode == 'ar'
                    ? 'المزيد'
                    : 'More',
              ),
            ];
      void selectCompact(int index) {
        if (leading == null || index < leading) {
          _go(index);
          return;
        }
        showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (sheet) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (var i = leading; i < widget.destinations.length; i++)
                  ListTile(
                    leading: Icon(widget.destinations[i].icon),
                    title: Text(widget.destinations[i].label),
                    selected: current == i,
                    onTap: () {
                      Navigator.pop(sheet);
                      _go(i);
                    },
                  ),
              ],
            ),
          ),
        );
      }

      return Scaffold(
        key: _scaffoldKey,
        body: _layout(body),
        bottomNavigationBar: _bottomBar(
          _ClayDock(
            child: CompactNavigation(
              destinations: compact,
              currentIndex: leading == null
                  ? current
                  : current.clamp(0, leading),
              onSelected: selectCompact,
              keepSectionsVisible: widget.keepCompactSectionsVisible,
            ),
          ),
        ),
      );
    }

    _sideNavWidth = extended ? 248 + Space.sm * 2 : 112;
    final drawer = extended && widget.sidebarExtras != null
        ? null
        : widget.drawer;
    if (drawer == null) _drawerOpen = false;
    return Scaffold(
      key: _scaffoldKey,
      drawer: drawer,
      onDrawerChanged: drawer == null ? null : _drawerChanged,
      body: _layout(
        body,
        _ClayDock.rail(
          child: _Rail(
            destinations: widget.destinations,
            currentIndex: current,
            onSelected: _go,
            extended: extended,
            sidebarExtras: widget.sidebarExtras,
            onOpenAccount: drawer == null
                ? null
                : () => _scaffoldKey.currentState?.openDrawer(),
          ),
        ),
      ),
    );
  }
}

class _ClayDock extends StatelessWidget {
  const _ClayDock({required this.child}) : _rail = false;
  const _ClayDock.rail({required this.child}) : _rail = true;

  final Widget child;
  final bool _rail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dock = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: Radii.cardLarge,
        border: Border.all(color: Clay.seam(scheme)),
        boxShadow: Shadows.clay(scheme, raised: true),
      ),
      child: ClipRRect(borderRadius: Radii.cardLarge, child: child),
    );
    if (_rail) {
      return Padding(padding: const EdgeInsets.all(Space.sm), child: dock);
    }
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(
        Space.sm,
        Space.xxs,
        Space.sm,
        Space.sm,
      ),
      child: dock,
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({
    required this.destinations,
    required this.currentIndex,
    required this.onSelected,
    required this.extended,
    this.sidebarExtras,
    this.onOpenAccount,
  });

  final List<AppDestination> destinations;
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final bool extended;
  final Widget? sidebarExtras;
  final VoidCallback? onOpenAccount;

  @override
  Widget build(BuildContext context) {
    if (extended) {
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      return SizedBox(
        key: const ValueKey('app-sidebar'),
        width: 248,
        child: Material(
          color: scheme.surfaceContainerLowest,
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(Space.lg),
              children: [
                const AppBrandLockup(),
                const SizedBox(height: Space.xl),
                for (final (i, destination) in destinations.indexed) ...[
                  Material(
                    color: currentIndex == i
                        ? scheme.primaryContainer
                        : Colors.transparent,
                    shape: const RoundedRectangleBorder(
                      borderRadius: Radii.cardSmall,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: Space.sm,
                      ),
                      selected: currentIndex == i,
                      selectedColor: scheme.primary,
                      selectedTileColor: Colors.transparent,
                      leading: Icon(
                        currentIndex == i
                            ? destination.selectedIcon
                            : destination.icon,
                        size: 20,
                        color: currentIndex == i
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                      title: ReadableLabel(
                        destination.label,
                        style: theme.textTheme.labelLarge,
                        semanticsLabel: destination.semanticLabel,
                      ),
                      subtitle: destination.badge == null
                          ? null
                          : Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: NavScopeBadge(destination.badge!),
                            ),
                      onTap: () => onSelected(i),
                    ),
                  ),
                  const SizedBox(height: Space.xs),
                ],
                ?sidebarExtras,
              ],
            ),
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: IntrinsicHeight(
            child: NavigationRail(
              selectedIndex: currentIndex,
              onDestinationSelected: onSelected,
              labelType: NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.sm,
                  Space.md,
                  Space.sm,
                  Space.lg,
                ),
                child: const AppLogo(height: 28),
              ),
              trailing: onOpenAccount == null
                  ? null
                  : TextButton(
                      key: const ValueKey('patient-rail-account'),
                      onPressed: onOpenAccount,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.manage_accounts_outlined),
                          Text(
                            AppLocalizations.of(context)!.paDrawerAccount,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
              destinations: [
                for (final d in destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: SizedBox(
                      width: 72,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(d.label, textAlign: TextAlign.center),
                          if (d.badge != null) NavScopeBadge(d.badge!),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CompactNavigation extends StatelessWidget {
  const CompactNavigation({
    required this.destinations,
    required this.currentIndex,
    required this.onSelected,
    this.keepSectionsVisible = false,
    super.key,
  });

  final List<AppDestination> destinations;
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final bool keepSectionsVisible;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final theme = Theme.of(context);
      final scaler = MediaQuery.textScalerOf(context);
      final style = theme.textTheme.labelMedium?.copyWith(fontSize: 11);
      final slotWidth = constraints.maxWidth / destinations.length - 8;
      var fits = scaler.scale(11) / 11 <= 1.3;
      for (final destination in destinations) {
        final painter = TextPainter(
          text: TextSpan(text: destination.label, style: style),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout();
        fits = fits && painter.width <= slotWidth;
        painter.dispose();
      }
      if (fits || (keepSectionsVisible && scaler.scale(11) / 11 <= 1.3)) {
        Widget destination(AppDestination d) {
          final item = NavigationDestination(
            icon: Icon(d.icon),
            selectedIcon: Icon(d.selectedIcon),
            label: d.label,
            tooltip: d.label,
          );
          return keepSectionsVisible
              ? DefaultTextStyle.merge(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  child: item,
                )
              : item;
        }

        return NavigationBar(
          height: 80,
          selectedIndex: currentIndex,
          onDestinationSelected: onSelected,
          destinations: [for (final d in destinations) destination(d)],
        );
      }
      final selected = destinations[currentIndex];
      return Material(
        color: theme.colorScheme.surfaceContainerLowest,
        child: SafeArea(
          top: false,
          child: ListTile(
            minTileHeight: 64,
            leading: Icon(
              selected.selectedIcon,
              color: theme.colorScheme.primary,
            ),
            title: ReadableLabel(
              selected.label,
              style: theme.textTheme.titleSmall,
              semanticsLabel: selected.semanticLabel,
            ),
            subtitle: selected.badge == null
                ? null
                : Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: NavScopeBadge(selected.badge!),
                  ),
            trailing: const Icon(Icons.unfold_more),
            onTap: () async {
              final index = await showModalBottomSheet<int>(
                context: context,
                showDragHandle: true,
                isScrollControlled: true,
                builder: (context) => SafeArea(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * .7,
                    ),
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final (i, destination) in destinations.indexed)
                          ListTile(
                            minTileHeight: 56,
                            selected: i == currentIndex,
                            leading: Icon(destination.icon),
                            title: ReadableLabel(
                              destination.label,
                              semanticsLabel: destination.semanticLabel,
                            ),
                            subtitle: destination.badge == null
                                ? null
                                : Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: NavScopeBadge(destination.badge!),
                                  ),
                            trailing: i == currentIndex
                                ? const Icon(Icons.check)
                                : null,
                            onTap: () => Navigator.of(context).pop(i),
                          ),
                      ],
                    ),
                  ),
                ),
              );
              if (index != null) onSelected(index);
            },
          ),
        ),
      );
    },
  );
}
