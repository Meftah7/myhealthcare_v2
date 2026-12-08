library;

import 'package:flutter/foundation.dart';

import '../entities/family_link.dart';
import '../entities/user.dart';
import '../enums.dart';

typedef Account = User;

enum ProxyAccess { view, manage }

@immutable
class ProxyGrant {
  const ProxyGrant({
    required this.id,
    required this.patientId,
    required this.proxyAccountId,
    required this.access,
    required this.grantedAt,
  });

  static ProxyGrant? fromFamilyLink(FamilyLink link) {
    if (!link.isAccepted) return null;
    return ProxyGrant(
      id: link.id,
      patientId: link.ownerPatientId,
      proxyAccountId: link.viewerPatientId,
      access: link.permission == FamilyLinkPermission.manage
          ? ProxyAccess.manage
          : ProxyAccess.view,
      grantedAt: link.respondedAt ?? link.createdAt,
    );
  }

  final String id;
  final String patientId;
  final String proxyAccountId;
  final ProxyAccess access;
  final DateTime grantedAt;

  bool get canAct => access == ProxyAccess.manage;
}

@immutable
class PatientSubject {
  const PatientSubject({
    required this.actingAccountId,
    required this.patientId,
    this.grantId,
  });

  final String actingAccountId;
  final String patientId;

  final String? grantId;

  bool get isSelf => actingAccountId == patientId;

  @override
  bool operator ==(Object other) =>
      other is PatientSubject &&
      other.actingAccountId == actingAccountId &&
      other.patientId == patientId &&
      other.grantId == grantId;

  @override
  int get hashCode => Object.hash(actingAccountId, patientId, grantId);
}

enum CareTeamRole { primaryClinician, consultant, nurse, other }

@immutable
class CareTeamAssignment {
  const CareTeamAssignment({
    required this.id,
    required this.patientId,
    required this.staffId,
    required this.role,
    required this.assignedAt,
    this.assignedBy,
    this.endedAt,
  });

  final String id;
  final String patientId;
  final String staffId;
  final CareTeamRole role;
  final DateTime assignedAt;
  final String? assignedBy;
  final DateTime? endedAt;

  bool isActiveAt(DateTime at) =>
      !assignedAt.isAfter(at) && (endedAt == null || endedAt!.isAfter(at));
}

enum CredentialKind {
  medicalLicense,
  nursingLicense,
  other,
  dentalLicense,
  pharmacyLicense,
}

@immutable
class StaffCredential {
  const StaffCredential({
    required this.id,
    required this.staffId,
    required this.kind,
    required this.identifier,
    required this.recordedAt,
    this.issuer,
    this.validUntil,
    this.verifiedAt,
    this.revokedAt,
  });

  final String id;
  final String staffId;
  final CredentialKind kind;
  final String identifier;
  final DateTime recordedAt;
  final String? issuer;
  final DateTime? validUntil;
  final DateTime? verifiedAt;
  final DateTime? revokedAt;

  bool isValidAt(DateTime at) =>
      revokedAt == null && (validUntil == null || validUntil!.isAfter(at));
}
