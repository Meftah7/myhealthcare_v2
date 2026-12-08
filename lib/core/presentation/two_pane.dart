library;

import 'package:flutter/material.dart';

import '../../app/theme/theme.dart';
import '../../l10n/app_localizations.dart';
import 'states.dart';

class TwoPane extends StatelessWidget {
  const TwoPane({
    required this.list,
    required this.detail,
    this.listWidth = 380,
    this.placeholderIcon = Icons.article_outlined,
    this.placeholderMessage,
    super.key,
  });

  final Widget list;

  final Widget? detail;

  final double listWidth;

  final IconData placeholderIcon;

  final String? placeholderMessage;

  static bool isSplit(BuildContext context) {
    final size = WindowSize.of(context);
    final rail = size.isCompact
        ? 0
        : (size.isExpanded || size.isLarge ? 256 : 72);
    return MediaQuery.sizeOf(context).width - rail >= 801;
  }

  @override
  Widget build(BuildContext context) {
    if (!isSplit(context)) return list;

    final hairline = Theme.of(context).colorScheme.outlineVariant;
    return Row(
      children: [
        SizedBox(width: listWidth, child: list),
        VerticalDivider(width: 1, color: hairline),
        Expanded(
          child: SharedAxisSwitcher(
            child:
                detail ??
                EmptyState(
                  key: const ValueKey('two-pane-placeholder'),
                  icon: placeholderIcon,
                  message:
                      placeholderMessage ??
                      AppLocalizations.of(context)!.selectItemPlaceholder,
                ),
          ),
        ),
      ],
    );
  }
}

class PaneSelection extends StatelessWidget {
  const PaneSelection({required this.selected, required this.child, super.key});

  final bool selected;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!selected || !TwoPane.isSplit(context)) return child;
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: Radii.cardOf(context),
      ),
      child: child,
    );
  }
}
