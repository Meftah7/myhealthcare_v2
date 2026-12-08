library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/theme.dart';
import '../../../core/ui/patient/patient_components.dart';
import '../../../l10n/app_localizations.dart';
import '../../ai_chat/presentation/care_navigator_panel.dart';
import '../../booking/presentation/select_hospital_sheet.dart';
import '../../feedback/presentation/feedback_sheet.dart';
import '../domain/patient_catalog.dart';

Future<void> openCatalogItem(
  BuildContext context,
  WidgetRef ref,
  CatalogItem item,
) async {
  switch (item.action) {
    case CatalogActionKind.route:
      context.go(item.route!);
    case CatalogActionKind.explainReport:
      await startReportExplanation(context, ref);
    case CatalogActionKind.feedback:
      await showFeedbackSheet(context, ref);
    case CatalogActionKind.emergency:
      await context.push(AppRoutes.patientEmergency);
    case CatalogActionKind.selectHospital:
      await showSelectHospitalSheet(context);
    case CatalogActionKind.futureWork:
      await showFutureWorkSheet(context, item);
    case CatalogActionKind.serviceDetail:
      await context.push(item.route!);
    case CatalogActionKind.unavailable:
      await showUnavailableSheet(context, item);
  }
}

Future<void> startReportExplanation(BuildContext context, WidgetRef ref) =>
    pickDocumentForAssistant(ref);

Future<void> showFutureWorkSheet(BuildContext context, CatalogItem item) {
  final t = AppLocalizations.of(context)!;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          kPatientInset,
          0,
          kPatientInset,
          Space.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: IconTile(
                icon: item.icon,
                accent: PatientAccent.amber,
                size: 56,
              ),
            ),
            const SizedBox(height: Space.md),
            Text(
              item.title(t),
              textAlign: TextAlign.center,
              style: Theme.of(sheet).textTheme.titleLarge,
            ),
            const SizedBox(height: Space.xs),
            Center(child: FutureWorkBadge(label: t.paFutureWork)),
            const SizedBox(height: Space.sm),
            Text(
              t.paFutureWorkBody,
              textAlign: TextAlign.center,
              style: Theme.of(sheet).textTheme.bodyMedium?.copyWith(
                color: PatientPalette.of(sheet).textMuted,
              ),
            ),
            const SizedBox(height: Space.lg),
            SoftActionButton(
              label: t.paClose,
              onPressed: () => Navigator.of(sheet).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showUnavailableSheet(BuildContext context, CatalogItem item) {
  final t = AppLocalizations.of(context)!;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          kPatientInset,
          0,
          kPatientInset,
          Space.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: IconTile(
                icon: item.icon,
                accent: PatientAccent.neutral,
                size: 56,
              ),
            ),
            const SizedBox(height: Space.md),
            Text(
              item.title(t),
              textAlign: TextAlign.center,
              style: Theme.of(sheet).textTheme.titleLarge,
            ),
            const SizedBox(height: Space.xs),
            Text(
              t.paServiceUnavailableBody,
              textAlign: TextAlign.center,
              style: Theme.of(sheet).textTheme.bodyMedium?.copyWith(
                color: PatientPalette.of(sheet).textMuted,
              ),
            ),
            const SizedBox(height: Space.lg),
            SoftActionButton(
              label: t.paClose,
              onPressed: () => Navigator.of(sheet).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showEmergencySheet(BuildContext context) async {
  await context.push(AppRoutes.patientEmergency);
}
