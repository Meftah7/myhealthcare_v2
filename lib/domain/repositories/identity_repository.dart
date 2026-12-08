library;

import '../../core/result.dart';
import '../identity/identity.dart';

abstract interface class CareTeamRepository {
  Future<Result<List<CareTeamAssignment>>> forPatient(String patientId);

  Future<Result<List<CareTeamAssignment>>> activeForStaff(String staffId);

  Future<Result<CareTeamAssignment>> assign({
    required String patientId,
    required String staffId,
    required CareTeamRole role,
  });

  Future<Result<void>> end(String assignmentId);
}

abstract interface class StaffCredentialRepository {
  Future<Result<List<StaffCredential>>> forStaff(String staffId);

  Future<Result<StaffCredential>> record({
    required String staffId,
    required CredentialKind kind,
    required String identifier,
    String? issuer,
    DateTime? validUntil,
  });

  Future<Result<void>> revoke(String credentialId);
}
