/// Home/Services building blocks driven by [PatientCatalog]: the paged quick
/// tools, the service-promotion carousel and the Quick Access grid.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme.dart';
import '../../../core/presentation/pointer_input.dart';
import '../../../core/presentation/readable_label.dart';
import '../../../core/ui/patient/patient_components.dart';
import '../../../l10n/app_localizations.dart';
import '../application/catalog_dispatcher.dart';
import '../application/home_shortcuts.dart';
import '../domain/patient_catalog.dart';

/// A rounded icon tile with a short label under it.
class QuickAccessTile extends ConsumerWidget {
  const QuickAccessTile({required this.item, super.key});

  final CatalogItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final palette = PatientPalette.of(context);
    final title = item.title(t);
    // Scope first: anything outside the proposal reads "Future work" (a
    // working supplementary feature or a planned one); a missing core
    // destination reads "Not available".
    final hint = item.isFutureWork
        ? t.paFutureWork
        : !item.isAvailable
        ? t.paNotAvailableBadge
        : null;

    return Semantics(
      button: true,
      label: hint == null ? title : '$title, $hint',
      excludeSemantics: true,
      child: Material(
        color: palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: palette.divider),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('catalog-${item.id}'),
          onTap: () => openCatalogItem(context, ref, item),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 104),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.xxs,
                vertical: Space.sm,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconTile(
                    icon: item.icon,
                    accent: item.isAvailable
                        ? item.accent
                        : PatientAccent.neutral,
                    size: 44,
                  ),
                  const SizedBox(height: Space.xs),
                  ReadableLabel(
                    title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                      height: 1.25,
                    ),
                  ),
                  if (hint != null) ...[
                    const SizedBox(height: Space.xxs),
                    if (item.isFutureWork)
                      FutureWorkBadge(label: hint, compact: true)
                    else
                      Text(
                        hint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: palette.textMuted,
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A responsive grid of [QuickAccessTile]s: 2 columns on narrow phones or
/// large text, 3 on phones, 4 where there is room.
class CatalogGrid extends StatelessWidget {
  const CatalogGrid({required this.items, super.key});

  final List<CatalogItem> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final width = constraints.maxWidth;
        var columns = width >= 560 ? 4 : (width >= 300 ? 3 : 2);
        if (scale > 1.3) columns = columns > 2 ? columns - 1 : 2;
        if (scale > 1.7) columns = 2;
        // Never narrower than a readable tile; one column only when even two
        // would be too narrow (very large text on a small phone).
        final minTile = 96 * scale.clamp(1.0, 3.0);
        while (columns > 1 && width / columns < minTile) {
          columns--;
        }
        const gap = Space.sm;
        final tileWidth = (width - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in items)
              SizedBox(
                width: tileWidth,
                child: _ShortcutControl(
                  item: item,
                  child: QuickAccessTile(item: item),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Home features that are not already pinned in the shortcut row.
class QuickAccessSection extends ConsumerWidget {
  const QuickAccessSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pinned = ref
        .watch(homeShortcutsProvider.select((state) => state.items))
        .toSet();
    final groups = {
      for (final entry in PatientCatalog.quickAccess.entries)
        entry.key: entry.value.where((item) => !pinned.contains(item)).toList(),
    };
    if (groups.values.every((items) => items.isEmpty)) {
      return const SizedBox.shrink();
    }

    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final palette = PatientPalette.of(context);
    String groupTitle(QuickAccessGroup g) => switch (g) {
      QuickAccessGroup.records => t.paGroupRecords,
      QuickAccessGroup.care => t.paGroupCare,
    };
    return Column(
      key: const ValueKey('quick-access'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(t.paQuickAccess, subtitle: t.paQuickAccessSubtitle),
        for (final entry in groups.entries)
          if (entry.value.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: Space.xs, bottom: Space.sm),
              child: Text(
                groupTitle(entry.key),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: palette.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            CatalogGrid(items: entry.value),
            const SizedBox(height: Space.sm),
          ],
      ],
    );
  }
}

/// The patient's pinned shortcuts, with an editor shared across both tabs.
class QuickToolsPager extends ConsumerStatefulWidget {
  const QuickToolsPager({super.key});

  @override
  ConsumerState<QuickToolsPager> createState() => _QuickToolsPagerState();
}

class _QuickToolsPagerState extends ConsumerState<QuickToolsPager> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final shortcuts = ref.watch(homeShortcutsProvider);
    return SurfaceCard(
      padding: const EdgeInsets.all(Space.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ShortcutEditButton(),
          ),
          if (shortcuts.editing)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.sm),
              child: Text(t.paEditShortcutsHint),
            )
          else if (shortcuts.items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(Space.sm),
              child: Text(t.paShortcutsEmpty),
            ),
          if (shortcuts.items.isNotEmpty) ...[
            LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                controller: _controller,
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final item in shortcuts.items)
                      SizedBox(
                        width: (constraints.maxWidth / 4).clamp(112, 190),
                        child: _ShortcutControl(
                          item: item,
                          remove: true,
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              Space.xs,
                              shortcuts.editing ? Space.xl : Space.xs,
                              Space.xs,
                              Space.xs,
                            ),
                            child: _ToolTile(item: item),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            _ScrollArrows(
              controller: _controller,
              step: (position) => position.viewportDimension * .8,
              previousTooltip: t.htPreviousShortcuts,
              nextTooltip: t.htNextShortcuts,
            ),
          ],
        ],
      ),
    );
  }
}

class ShortcutEditButton extends ConsumerWidget {
  const ShortcutEditButton({this.showWhenIdle = true, super.key});

  final bool showWhenIdle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final (editing, saving) = ref.watch(
      homeShortcutsProvider.select((state) => (state.editing, state.saving)),
    );
    if (!editing && !showWhenIdle) return const SizedBox.shrink();
    return TextButton.icon(
      key: ValueKey(editing ? 'shortcuts-save' : 'shortcuts-edit'),
      icon: Icon(editing ? Icons.check : Icons.edit_outlined, size: 18),
      label: Text(editing ? t.saveButton : t.editAction),
      onPressed: saving
          ? null
          : () async {
              final shortcuts = ref.read(homeShortcutsProvider.notifier);
              if (!editing) {
                shortcuts.startEditing();
              } else if (!await shortcuts.save() && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(t.settingSaveFailedMessage)),
                );
              }
            },
    );
  }
}

class _ShortcutControl extends ConsumerWidget {
  const _ShortcutControl({
    required this.item,
    required this.child,
    this.remove = false,
    this.atStart = false,
  });

  final CatalogItem item;
  final Widget child;
  final bool remove;
  final bool atStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (showControl, saving) = ref.watch(
      homeShortcutsProvider.select(
        (state) => (
          state.editing && (remove || !state.items.contains(item)),
          state.saving,
        ),
      ),
    );
    if (!showControl) return child;
    final t = AppLocalizations.of(context)!;
    final action = remove ? t.removeButton : t.addButton;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        PositionedDirectional(
          top: atStart ? Space.sm : 0,
          start: atStart ? Space.sm : null,
          end: atStart ? null : 0,
          child: IconButton.filledTonal(
            key: ValueKey('shortcut-${remove ? 'remove' : 'add'}-${item.id}'),
            tooltip: '$action · ${item.title(t)}',
            icon: Icon(remove ? Icons.remove : Icons.add, size: 20),
            style: IconButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: remove ? Colors.red : Colors.green,
            ),
            onPressed: saving
                ? null
                : () => ref
                      .read(homeShortcutsProvider.notifier)
                      .setPinned(item, pinned: !remove),
          ),
        ),
      ],
    );
  }
}

/// "<" / ">" buttons under a horizontal row, scrolling it by [step]. Shown
/// only to mouse and trackpad users ([PointerInput.usesMouse]): on a touch
/// screen the row is simply swiped, so the buttons would only take up room.
class _ScrollArrows extends StatelessWidget {
  const _ScrollArrows({
    required this.controller,
    required this.step,
    required this.previousTooltip,
    required this.nextTooltip,
  });

  final ScrollController controller;

  /// How far one press scrolls, given the row's current position.
  final double Function(ScrollPosition position) step;

  final String previousTooltip;
  final String nextTooltip;

  @override
  Widget build(BuildContext context) {
    if (!PointerInput.usesMouse(context)) return const SizedBox.shrink();
    void browse(bool forward) {
      if (!controller.hasClients) return;
      final position = controller.position;
      final target = (position.pixels + (forward ? 1 : -1) * step(position))
          .clamp(position.minScrollExtent, position.maxScrollExtent);
      unawaited(
        controller.animateTo(
          target,
          duration: Motion.reduced(context) ? Duration.zero : Motion.medium,
          curve: Motion.standard,
        ),
      );
    }

    return Row(
      key: const ValueKey('scroll-arrows'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: previousTooltip,
          onPressed: () => browse(false),
          icon: const BackButtonIcon(),
        ),
        IconButton(
          tooltip: nextTooltip,
          onPressed: () => browse(true),
          icon: Icon(
            Directionality.of(context) == TextDirection.rtl
                ? Icons.arrow_back
                : Icons.arrow_forward,
          ),
        ),
      ],
    );
  }
}

class _ToolTile extends ConsumerWidget {
  const _ToolTile({required this.item});

  final CatalogItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final palette = PatientPalette.of(context);
    return Semantics(
      button: true,
      label: item.isFutureWork
          ? '${item.title(t)}, ${t.paFutureWork}'
          : item.title(t),
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('tool-${item.id}'),
        borderRadius: BorderRadius.circular(18),
        onTap: () => openCatalogItem(context, ref, item),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconTile(
              icon: item.icon,
              accent: item.isAvailable ? item.accent : PatientAccent.neutral,
              size: 56,
            ),
            const SizedBox(height: Space.xs),
            ReadableLabel(
              item.title(t),
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: item.isAvailable ? palette.text : palette.textMuted,
                height: 1.2,
              ),
            ),
            if (item.isFutureWork) ...[
              const SizedBox(height: Space.xxs),
              FutureWorkBadge(label: t.paFutureWork, compact: true),
            ],
          ],
        ),
      ),
    );
  }
}

/// A large rounded service card with artwork, a title, a description and an action.
class ServicePromotionCard extends ConsumerWidget {
  const ServicePromotionCard({required this.item, this.width, super.key});

  // Above this scale the carousel gives each card the full available width
  // and lets its text determine its height.
  static const double _maxCarouselTextScale = 1.6;

  /// Height of the coloured artwork band at the top of the card.
  static const double _bandHeight = 112;

  /// The small icon tile in the band's top-start corner, and its inset.
  static const double _tileSize = 40;
  static const double _tileInset = Space.md;

  final CatalogItem item;
  final double? width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final palette = PatientPalette.of(context);
    final (fg, bg) = item.accent.colors(palette);
    final largeText =
        MediaQuery.textScalerOf(context).scale(14) > 14 * _maxCarouselTextScale;
    final badgeBelowArtwork = item.isFutureWork && largeText;
    final badgeInArtwork = item.isFutureWork && !badgeBelowArtwork;

    Widget cardText(String text, TextStyle? style, int maxLines) => largeText
        ? ReadableLabel(text, style: style)
        : Text(
            text,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: style,
          );

    final card = SizedBox(
      width: width,
      child: SurfaceCard(
        padding: EdgeInsets.zero,
        onTap: () => openCatalogItem(context, ref, item),
        semanticLabel: item.title(t),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Original vector artwork: a soft gradient band with the
            // service glyph — no screenshot crops or third-party media.
            Container(
              height: _bandHeight,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                  colors: [bg, Color.alphaBlend(fg.withValues(alpha: .18), bg)],
                ),
              ),
              // Clips the artwork at the band's edges.
              clipBehavior: Clip.hardEdge,
              child: Stack(
                children: [
                  if (item.illustration case final art?)
                    // The artwork region: from just past the icon tile to a
                    // small inset from the end, down to the band's bottom
                    // edge. A "Future work" badge takes its top and the
                    // picture fills only the space below it, so the two
                    // never overlap — even with large text. BoxFit.contain
                    // keeps each picture's own proportions and lets a narrow
                    // card shrink it rather than crowd the tile.
                    PositionedDirectional(
                      start: 0,
                      end: Space.sm,
                      top: badgeInArtwork ? Space.sm : Space.xs,
                      bottom: 0,
                      child: LayoutBuilder(
                        // Starts past the icon tile, or — when the item asks
                        // for a share of the banner — at that share from the
                        // end, whichever leaves the tile more room.
                        builder: (context, box) => Padding(
                          padding: EdgeInsetsDirectional.only(
                            start: math.max(
                              _tileInset + _tileSize + Space.sm,
                              switch (item.illustrationWidthFactor) {
                                final share? =>
                                  (box.maxWidth + Space.sm) * (1 - share),
                                null => 0.0,
                              },
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (badgeInArtwork) ...[
                                FutureWorkBadge(label: t.paFutureWork),
                                const SizedBox(height: Space.xxs),
                              ],
                              Expanded(
                                child: Image.asset(
                                  art,
                                  key: ValueKey(
                                    'service-illustration-${item.id}',
                                  ),
                                  fit: BoxFit.contain,
                                  alignment: AlignmentDirectional.bottomEnd,
                                  excludeFromSemantics: true,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else ...[
                    PositionedDirectional(
                      end: -12,
                      bottom: -18,
                      child: Icon(
                        item.icon,
                        size: 120,
                        color: fg.withValues(alpha: .16),
                      ),
                    ),
                    if (badgeInArtwork)
                      PositionedDirectional(
                        end: Space.sm,
                        top: Space.sm,
                        child: FutureWorkBadge(label: t.paFutureWork),
                      ),
                  ],
                  PositionedDirectional(
                    start: _tileInset,
                    top: _tileInset,
                    child: Container(
                      width: _tileSize,
                      height: _tileSize,
                      decoration: BoxDecoration(
                        color: palette.card,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(item.icon, color: fg, size: 22),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.md,
                Space.sm,
                Space.md,
                Space.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (badgeBelowArtwork) ...[
                    FutureWorkBadge(label: t.paFutureWork, compact: true),
                    const SizedBox(height: Space.xs),
                  ],
                  cardText(
                    item.title(t),
                    theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: palette.text,
                    ),
                    1,
                  ),
                  if (item.description != null) ...[
                    const SizedBox(height: 2),
                    cardText(
                      item.description!(t),
                      theme.textTheme.bodyMedium?.copyWith(
                        color: palette.textMuted,
                      ),
                      2,
                    ),
                  ],
                  const SizedBox(height: Space.xs),
                  Row(
                    children: [
                      Text(
                        item.isAvailable
                            ? t.paOpenAction
                            : t.paNotAvailableBadge,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: item.isAvailable
                              ? palette.link
                              : palette.textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Directionality.of(context) == TextDirection.rtl
                            ? Icons.arrow_back
                            : Icons.arrow_forward,
                        size: 16,
                        color: palette.link,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return _ShortcutControl(item: item, atStart: true, child: card);
  }
}

/// One horizontal carousel of [ServicePromotionCard]s — never auto-moving;
/// the next card peeks in so it reads as swipeable. Every card is also a
/// normal focusable button, so it works without swiping, and mouse users get
/// "<" / ">" buttons that move one card at a time. At large text sizes the
/// cards stack vertically with enough room for their full text.
class ServiceCarousel extends StatefulWidget {
  const ServiceCarousel({required this.items, super.key});

  final List<CatalogItem> items;

  @override
  State<ServiceCarousel> createState() => _ServiceCarouselState();
}

class _ServiceCarouselState extends State<ServiceCarousel> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    if (scale > ServicePromotionCard._maxCarouselTextScale) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.sm,
        children: [
          for (final item in widget.items) ServicePromotionCard(item: item),
        ],
      );
    }

    final t = AppLocalizations.of(context)!;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth * .78).clamp(220.0, 340.0);
        return Column(
          children: [
            SizedBox(
              height: 250 * math.max(1.0, scale),
              child: ListView.separated(
                controller: _controller,
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: widget.items.length,
                separatorBuilder: (_, _) => const SizedBox(width: Space.sm),
                itemBuilder: (_, i) => ServicePromotionCard(
                  item: widget.items[i],
                  width: cardWidth,
                ),
              ),
            ),
            _ScrollArrows(
              controller: _controller,
              step: (_) => cardWidth + Space.sm,
              previousTooltip: t.paPreviousServices,
              nextTooltip: t.paNextServices,
            ),
          ],
        );
      },
    );
  }
}
