library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/theme.dart';

class ScrollableHeaderBody extends StatelessWidget {
  const ScrollableHeaderBody({
    required this.header,
    required this.body,
    super.key,
  });

  final Widget header;
  final Widget body;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Column(
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: constraints.maxHeight * .4),
          child: SingleChildScrollView(child: header),
        ),
        Expanded(child: body),
      ],
    ),
  );
}

class BentoCell {
  const BentoCell({required this.child, this.flex = 1}) : assert(flex > 0);

  final Widget child;
  final int flex;
}

class BentoGrid extends StatelessWidget {
  const BentoGrid({required this.rows, this.gap = Space.sm, super.key});

  final List<BentoRow> rows;
  final double gap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < rows.length; i++) ...[
        if (i > 0) SizedBox(height: gap),
        rows[i],
      ],
    ],
  );
}

class BentoRow extends StatelessWidget {
  const BentoRow({
    required this.cells,
    this.stackedChildren,
    this.gap = Space.sm,
    this.minWideWidth = 720,
    super.key,
  });

  final List<BentoCell> cells;

  final List<Widget>? stackedChildren;
  final double gap;
  final double minWideWidth;

  @override
  Widget build(BuildContext context) {
    assert(cells.isNotEmpty);
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final stacked =
            cells.length == 1 ||
            constraints.maxWidth < minWideWidth ||
            textScale > 1.6;

        if (stacked) {
          final children =
              stackedChildren ?? [for (final cell in cells) cell.child];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(height: gap),
                children[i],
              ],
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < cells.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              Expanded(flex: cells[i].flex, child: cells[i].child),
            ],
          ],
        );
      },
    );
  }
}

class SectionColumns extends StatelessWidget {
  const SectionColumns({
    required this.primary,
    required this.secondary,
    this.gap = Space.lg,
    super.key,
  });

  final List<Widget> primary;

  final List<Widget> secondary;

  final double gap;

  @override
  Widget build(BuildContext context) {
    final size = WindowSize.of(context);

    if (!size.usesPanes) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [...primary, ...secondary],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: primary,
          ),
        ),
        SizedBox(width: gap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: secondary,
          ),
        ),
      ],
    );
  }
}

class CardColumns extends StatelessWidget {
  const CardColumns({required this.children, this.gap = Space.sm, super.key});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final columns = WindowSize.of(context).usesPanes ? 2 : 1;

    if (columns == 1 || children.length < 2) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: gap),
            children[i],
          ],
        ],
      );
    }

    final lanes = List.generate(columns, (_) => <Widget>[]);
    for (var i = 0; i < children.length; i++) {
      lanes[i % columns].add(children[i]);
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var c = 0; c < columns; c++) ...[
          if (c > 0) SizedBox(width: gap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < lanes[c].length; i++) ...[
                  if (i > 0) SizedBox(height: gap),
                  lanes[c][i],
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class TileGrid extends StatelessWidget {
  const TileGrid({required this.children, this.minTileWidth = 168, super.key});

  final List<Widget> children;

  final double minTileWidth;

  static double rowHeight(BuildContext context) {
    const verticalPadding = Space.sm * 2;
    const medallion = 34.0;
    const titleSmallLineHeight = 20.0;
    final line = MediaQuery.textScalerOf(context).scale(titleSmallLineHeight);
    return verticalPadding + math.max(medallion, line * 2) + Space.xxs;
  }

  @override
  Widget build(BuildContext context) {
    return AdaptiveColumns(
      minChildWidth: minTileWidth,
      maxColumns: WindowSize.of(context).tileColumns,
      children: children,
    );
  }
}

class MetricRow extends StatelessWidget {
  const MetricRow({
    required this.children,
    this.maxTileWidth = 260,
    this.divided = false,
    super.key,
  });

  final List<Widget> children;
  final double maxTileWidth;
  final bool divided;

  @override
  Widget build(BuildContext context) {
    return AdaptiveColumns(
      minChildWidth: 156,
      maxColumns: children.length,
      children: children,
    );
  }
}

class AdaptiveColumns extends StatelessWidget {
  const AdaptiveColumns({
    required this.children,
    this.minChildWidth = 180,
    this.maxColumns = 3,
    this.gap = Space.sm,
    super.key,
  });

  final List<Widget> children;
  final double minChildWidth;
  final int maxColumns;
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = math.max(
        1.0,
        MediaQuery.textScalerOf(context).scale(16) / 16,
      );
      final count =
          ((constraints.maxWidth + gap) / (minChildWidth * scale + gap))
              .floor()
              .clamp(1, math.max(1, maxColumns));
      final width = (constraints.maxWidth - gap * (count - 1)) / count;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

class AdaptiveFormRow extends StatelessWidget {
  const AdaptiveFormRow({
    required this.children,
    this.minChildWidth = 200,
    super.key,
  });

  final List<Widget> children;
  final double minChildWidth;

  @override
  Widget build(BuildContext context) => AdaptiveColumns(
    minChildWidth: minChildWidth,
    maxColumns: children.length,
    children: children,
  );
}
