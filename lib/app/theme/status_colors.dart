library;

import 'package:flutter/material.dart';

@immutable
class ClinicalStatusStyle {
  const ClinicalStatusStyle({
    required this.container,
    required this.onContainer,
    required this.icon,
  });

  final Color container;
  final Color onContainer;
  final IconData icon;

  ClinicalStatusStyle _lerp(ClinicalStatusStyle other, double t) {
    return ClinicalStatusStyle(
      container: Color.lerp(container, other.container, t)!,
      onContainer: Color.lerp(onContainer, other.onContainer, t)!,
      icon: t < 0.5 ? icon : other.icon,
    );
  }
}

@immutable
class ClinicalStatusColors extends ThemeExtension<ClinicalStatusColors> {
  const ClinicalStatusColors({
    required this.riskLow,
    required this.riskMedium,
    required this.riskHigh,
    required this.labNormal,
    required this.labLow,
    required this.labHigh,
    required this.labCritical,
    required this.severityInfo,
    required this.severityWarning,
    required this.severityUrgent,
  });

  final ClinicalStatusStyle riskLow;

  final ClinicalStatusStyle riskMedium;

  final ClinicalStatusStyle riskHigh;

  final ClinicalStatusStyle labNormal;

  final ClinicalStatusStyle labLow;

  final ClinicalStatusStyle labHigh;

  final ClinicalStatusStyle labCritical;

  final ClinicalStatusStyle severityInfo;

  final ClinicalStatusStyle severityWarning;

  final ClinicalStatusStyle severityUrgent;

  ClinicalStatusStyle riskFor(double probability) {
    if (probability > 0.66) return riskHigh;
    if (probability >= 0.33) return riskMedium;
    return riskLow;
  }

  static const ClinicalStatusColors light = ClinicalStatusColors(
    riskLow: ClinicalStatusStyle(
      container: Color(0xFFE4F3EA),
      onContainer: Color(0xFF216746),
      icon: Icons.check_circle_outline,
    ),
    riskMedium: ClinicalStatusStyle(
      container: Color(0xFFFFF2DD),
      onContainer: Color(0xFF8A5109),
      icon: Icons.error_outline,
    ),
    riskHigh: ClinicalStatusStyle(
      container: Color(0xFFFCE8E7),
      onContainer: Color(0xFFA13432),
      icon: Icons.warning_amber_rounded,
    ),
    labNormal: ClinicalStatusStyle(
      container: Color(0xFFE7E9E9),
      onContainer: Color(0xFF3F4948),
      icon: Icons.remove,
    ),
    labLow: ClinicalStatusStyle(
      container: Color(0xFFEEF4FC),
      onContainer: Color(0xFF3D719F),
      icon: Icons.south,
    ),
    labHigh: ClinicalStatusStyle(
      container: Color(0xFFFFF2DD),
      onContainer: Color(0xFF8A5109),
      icon: Icons.north,
    ),
    labCritical: ClinicalStatusStyle(
      container: Color(0xFFFCE8E7),
      onContainer: Color(0xFFA13432),
      icon: Icons.priority_high,
    ),
    severityInfo: ClinicalStatusStyle(
      container: Color(0xFFE7E9E9),
      onContainer: Color(0xFF3F4948),
      icon: Icons.info_outline,
    ),
    severityWarning: ClinicalStatusStyle(
      container: Color(0xFFFFF2DD),
      onContainer: Color(0xFF8A5109),
      icon: Icons.error_outline,
    ),
    severityUrgent: ClinicalStatusStyle(
      container: Color(0xFFFCE8E7),
      onContainer: Color(0xFFA13432),
      icon: Icons.notification_important,
    ),
  );

  static const ClinicalStatusColors dark = ClinicalStatusColors(
    riskLow: ClinicalStatusStyle(
      container: Color(0xFF12352F),
      onContainer: Color(0xFFA6E9DD),
      icon: Icons.check_circle_outline,
    ),
    riskMedium: ClinicalStatusStyle(
      container: Color(0xFF3A2E12),
      onContainer: Color(0xFFF4D9A6),
      icon: Icons.error_outline,
    ),
    riskHigh: ClinicalStatusStyle(
      container: Color(0xFF4A2120),
      onContainer: Color(0xFFF6C9C7),
      icon: Icons.warning_amber_rounded,
    ),
    labNormal: ClinicalStatusStyle(
      container: Color(0xFF2A2F2F),
      onContainer: Color(0xFFC4C7C6),
      icon: Icons.remove,
    ),
    labLow: ClinicalStatusStyle(
      container: Color(0xFF152C3D),
      onContainer: Color(0xFFBBD4EC),
      icon: Icons.south,
    ),
    labHigh: ClinicalStatusStyle(
      container: Color(0xFF3A2E12),
      onContainer: Color(0xFFF4D9A6),
      icon: Icons.north,
    ),
    labCritical: ClinicalStatusStyle(
      container: Color(0xFF4A1F1E),
      onContainer: Color(0xFFF8C6C4),
      icon: Icons.priority_high,
    ),
    severityInfo: ClinicalStatusStyle(
      container: Color(0xFF2A2F2F),
      onContainer: Color(0xFFC4C7C6),
      icon: Icons.info_outline,
    ),
    severityWarning: ClinicalStatusStyle(
      container: Color(0xFF3A2E12),
      onContainer: Color(0xFFF4D9A6),
      icon: Icons.error_outline,
    ),
    severityUrgent: ClinicalStatusStyle(
      container: Color(0xFF4A1F1E),
      onContainer: Color(0xFFF8C6C4),
      icon: Icons.notification_important,
    ),
  );

  @override
  ClinicalStatusColors copyWith({
    ClinicalStatusStyle? riskLow,
    ClinicalStatusStyle? riskMedium,
    ClinicalStatusStyle? riskHigh,
    ClinicalStatusStyle? labNormal,
    ClinicalStatusStyle? labLow,
    ClinicalStatusStyle? labHigh,
    ClinicalStatusStyle? labCritical,
    ClinicalStatusStyle? severityInfo,
    ClinicalStatusStyle? severityWarning,
    ClinicalStatusStyle? severityUrgent,
  }) {
    return ClinicalStatusColors(
      riskLow: riskLow ?? this.riskLow,
      riskMedium: riskMedium ?? this.riskMedium,
      riskHigh: riskHigh ?? this.riskHigh,
      labNormal: labNormal ?? this.labNormal,
      labLow: labLow ?? this.labLow,
      labHigh: labHigh ?? this.labHigh,
      labCritical: labCritical ?? this.labCritical,
      severityInfo: severityInfo ?? this.severityInfo,
      severityWarning: severityWarning ?? this.severityWarning,
      severityUrgent: severityUrgent ?? this.severityUrgent,
    );
  }

  @override
  ClinicalStatusColors lerp(covariant ClinicalStatusColors? other, double t) {
    if (other == null) return this;
    return ClinicalStatusColors(
      riskLow: riskLow._lerp(other.riskLow, t),
      riskMedium: riskMedium._lerp(other.riskMedium, t),
      riskHigh: riskHigh._lerp(other.riskHigh, t),
      labNormal: labNormal._lerp(other.labNormal, t),
      labLow: labLow._lerp(other.labLow, t),
      labHigh: labHigh._lerp(other.labHigh, t),
      labCritical: labCritical._lerp(other.labCritical, t),
      severityInfo: severityInfo._lerp(other.severityInfo, t),
      severityWarning: severityWarning._lerp(other.severityWarning, t),
      severityUrgent: severityUrgent._lerp(other.severityUrgent, t),
    );
  }
}

extension ClinicalStatusThemeX on ThemeData {
  ClinicalStatusColors get clinicalStatus =>
      extension<ClinicalStatusColors>() ?? ClinicalStatusColors.light;
}
