library;

import '../../core/result.dart';
import '../entities/entities.dart';
import '../enums.dart';

abstract interface class FamilyLinkRepository {
  Future<Result<List<FamilyLink>>> incomingRequests(String ownerPatientId);

  Future<Result<List<FamilyLink>>> outgoingRequests(String viewerPatientId);

  Future<Result<List<FamilyLink>>> linkedAccounts(String viewerPatientId);

  Future<Result<List<FamilyLink>>> viewersOfMe(String ownerPatientId);

  Future<Result<FamilyLink?>> activeLink({
    required String viewerPatientId,
    required String ownerPatientId,
  });

  Future<Result<FamilyLink>> request({
    required String ownerPatientId,
    required String viewerPatientId,
    required FamilyLinkPermission permission,
  });

  Future<Result<FamilyLink>> accept({
    required String linkId,
    required String actingPatientId,
  });

  Future<Result<void>> decline({
    required String linkId,
    required String actingPatientId,
  });

  Future<Result<void>> unlink({
    required String linkId,
    required String actingPatientId,
  });
}
