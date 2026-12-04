/// The Services tab features Home Visits above a single catalogue grid.
library;

import 'package:flutter/material.dart';

import '../../../app/theme/theme.dart';
import '../../../core/presentation/app_scaffold.dart';
import '../../../core/ui/patient/patient_components.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/patient_catalog.dart';
import 'catalog_widgets.dart';

class ServicesScreen extends StatelessWidget {
  const ServicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return PatientPageScaffold(
      header: Row(
        children: [
          const ShellMenuButton(),
          const SizedBox(width: Space.xxs),
          Expanded(child: PatientPageTitle(t.paServices)),
          const ShortcutEditButton(showWhenIdle: false),
        ],
      ),
      children: [
        const SizedBox(height: Space.sm),
        ServicePromotionCard(item: PatientCatalog.homeVisits),
        const SizedBox(height: Space.md),
        CatalogGrid(items: PatientCatalog.services),
      ],
    );
  }
}
