library;

import '../../core/result.dart';
import '../entities/entities.dart';
import '../enums.dart';

class PatientRegistration {
  const PatientRegistration({
    required this.fullName,
    required this.email,
    required this.password,
    this.phone,
    this.dob,
    this.gender,
    this.nationalId,
    this.bloodType,
    this.allergies = const [],
    this.chronicConditions = const [],
    this.emergencyContact,
  });

  final String fullName;
  final String email;
  final String password;
  final String? phone;
  final DateTime? dob;
  final Gender? gender;
  final String? nationalId;
  final String? bloodType;
  final List<String> allergies;
  final List<String> chronicConditions;
  final String? emergencyContact;
}

class RecoveryChallenge {
  const RecoveryChallenge({
    required this.challengeId,
    required this.expiresAt,
    required this.selfService,
  });

  final String challengeId;
  final DateTime expiresAt;

  final bool selfService;
}

abstract interface class AuthRepository {
  Future<Result<User>> login({required String email, required String password});

  Future<Result<User>> demoSignIn(String userId);

  Future<Result<void>> reauthenticate(String password);

  Future<void> signOut({String reason = 'signed_out'});

  Future<Result<Patient>> registerPatient(PatientRegistration registration);

  Future<Result<bool>> requiresPasswordChange(String userId);

  Future<Result<bool>> isEmailRegistered(String email);

  Future<Result<bool>> isNationalIdRegistered(String nationalId);

  Future<Result<void>> changePassword({
    required String userId,
    required String currentPassword,
    required String newPassword,
  });

  Future<Result<RecoveryChallenge>> startRecovery(String identifier);

  Future<Result<void>> completeRecovery({
    required String challengeId,
    required String code,
    required String newPassword,
  });

  Future<Result<void>> requestPasswordReset(String identifier);
}

abstract interface class UserRepository {
  Future<Result<User>> byId(String id);

  Future<Result<List<User>>> byRole(UserRole role);

  Future<Result<List<Staff>>> staffInDepartment(String departmentId);

  Future<Result<List<Staff>>> allStaff();

  Future<Result<Staff>> staffById(String id);

  Future<Result<void>> setPresence({
    required String id,
    required PresenceStatus status,
  });

  Stream<User?> watchById(String id);

  Future<Result<Staff>> createStaff({
    required String fullName,
    required String email,
    required String temporaryPassword,
    String? specialty,
    String? departmentId,
    String? licenseNo,
    String? jobTitle,
  });

  Future<Result<User>> createAdmin({
    required String fullName,
    required String email,
    required String temporaryPassword,
  });

  Future<Result<void>> setActive({required String id, required bool active});

  Future<Result<void>> setAvatarPath({required String id, String? avatarPath});

  Future<Result<void>> resetPassword({
    required String id,
    required String newPassword,
  });

  Future<Result<void>> resetPasswordAndResolve({
    required String id,
    required String newPassword,
    required String adminId,
  });

  Future<Result<Set<String>>> userIdsWithPendingPasswordResetRequests();

  Future<Result<void>> resolvePasswordResetRequests({
    required String userId,
    required String staffId,
  });
}
