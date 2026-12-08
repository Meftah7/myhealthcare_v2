library;

import 'package:flutter/material.dart';

import '../../app/theme/theme.dart';
import '../../domain/enums.dart';
import '../../l10n/app_localizations.dart';
import '../i18n/enum_labels.dart';
import 'readable_label.dart';

class StatusPill extends StatelessWidget {
  const StatusPill({
    required this.label,
    required this.icon,
    required this.container,
    required this.onContainer,
    this.dense = false,
    super.key,
  });

  StatusPill.clinical(
    ClinicalStatusStyle style, {
    required this.label,
    this.dense = false,
    super.key,
  }) : icon = style.icon,
       container = style.container,
       onContainer = style.onContainer;

  final String label;
  final IconData icon;
  final Color container;
  final Color onContainer;

  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? Space.xs : Space.sm,
        vertical: Space.xxs,
      ),
      decoration: BoxDecoration(color: container, borderRadius: Radii.chip),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: onContainer),
          const SizedBox(width: Space.xxs),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: onContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class RiskBadge extends StatelessWidget {
  const RiskBadge(this.band, {super.key});

  final RiskBand band;

  @override
  Widget build(BuildContext context) {
    final ramp = Theme.of(context).clinicalStatus;
    final t = AppLocalizations.of(context)!;
    final (style, label) = switch (band) {
      RiskBand.low => (ramp.riskLow, t.riskBadgeLow),
      RiskBand.medium => (ramp.riskMedium, t.riskBadgeMedium),
      RiskBand.high => (ramp.riskHigh, t.riskBadgeHigh),
    };
    return StatusPill.clinical(style, label: label);
  }
}

class AppointmentStatusPill extends StatelessWidget {
  const AppointmentStatusPill(this.status, {this.dense = false, super.key});

  final AppointmentStatus status;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, bg, fg) = switch (status) {
      AppointmentStatus.booked => (
        Icons.event_outlined,
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      AppointmentStatus.checkedIn || AppointmentStatus.confirmed => (
        Icons.event_available_outlined,
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      AppointmentStatus.inProgress => (
        Icons.medical_services_outlined,
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      AppointmentStatus.completed => (
        Icons.check_circle_outline,
        scheme.surfaceContainerHighest,
        scheme.onSurfaceVariant,
      ),
      AppointmentStatus.cancelled => (
        Icons.cancel_outlined,
        scheme.surfaceContainerHighest,
        scheme.onSurfaceVariant,
      ),
      AppointmentStatus.noShow => (
        Icons.person_off_outlined,
        scheme.errorContainer,
        scheme.onErrorContainer,
      ),
    };
    return StatusPill(
      label: status.label(context),
      icon: icon,
      container: bg,
      onContainer: fg,
      dense: dense,
    );
  }
}

class SeverityChip extends StatelessWidget {
  const SeverityChip(this.severity, {super.key});

  final Severity severity;

  @override
  Widget build(BuildContext context) {
    final ramp = Theme.of(context).clinicalStatus;
    final t = AppLocalizations.of(context)!;
    final (style, label) = switch (severity) {
      Severity.info => (ramp.severityInfo, t.severityChipInfo),
      Severity.warning => (ramp.severityWarning, t.severityChipReview),
      Severity.urgent => (ramp.severityUrgent, t.severityChipUrgent),
    };
    return StatusPill.clinical(style, label: label);
  }
}

class AbnormalValueIndicator extends StatelessWidget {
  const AbnormalValueIndicator({
    required this.flag,
    required this.valueText,
    this.referenceText,
    super.key,
  });

  final AbnormalFlag flag;
  final String valueText;
  final String? referenceText;

  @override
  Widget build(BuildContext context) {
    final ramp = Theme.of(context).clinicalStatus;
    final style = switch (flag) {
      AbnormalFlag.normal => ramp.labNormal,
      AbnormalFlag.low => ramp.labLow,
      AbnormalFlag.high => ramp.labHigh,
      AbnormalFlag.critical => ramp.labCritical,
      AbnormalFlag.unknown => ClinicalStatusStyle(
        container: ramp.labNormal.container,
        onContainer: ramp.labNormal.onContainer,
        icon: Icons.help_outline,
      ),
    };
    final semantic = flag.label(context);
    final t = AppLocalizations.of(context)!;
    return Semantics(
      label:
          '$semantic: $valueText'
          '${referenceText == null ? '' : t.labReferenceSuffix(referenceText!)}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (flag != AbnormalFlag.normal)
            Icon(style.icon, size: 15, color: style.onContainer),
          if (flag != AbnormalFlag.normal) const SizedBox(width: Space.xxs),
          AppText.clinical(
            valueText,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: flag == AbnormalFlag.normal ? null : style.onContainer,
              fontWeight: flag == AbnormalFlag.normal ? null : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class AiDisclaimerBanner extends StatelessWidget {
  const AiDisclaimerBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Space.sm),
      color: theme.colorScheme.tertiaryContainer,
      child: Row(
        children: [
          Icon(
            Icons.auto_awesome,
            size: 16,
            color: theme.colorScheme.onTertiaryContainer,
          ),
          const SizedBox(width: Space.xs),
          Expanded(
            child: ReadableLabel(
              AppLocalizations.of(context)!.aiDisclaimer,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onTertiaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
