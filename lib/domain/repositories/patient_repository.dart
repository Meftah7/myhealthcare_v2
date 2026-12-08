library;

import '../../core/data/contracts.dart';
import '../../core/result.dart';
import '../entities/entities.dart';

class PatientLinkCandidate {
  const PatientLinkCandidate({required this.id, required this.fullName});

  final String id;
  final String fullName;
}

abstract interface class PatientRepository {
  Future<Result<Patient>> byId(String id);

  Future<Result<List<Patient>>> search(String query, {int limit = 50});

  Future<Result<List<PatientLinkCandidate>>> findLinkCandidate(
    String identifier,
  );

  Future<Result<List<Patient>>> all({int limit = 100, int offset = 0});

  Future<Result<List<Patient>>> clinicallyVisible({
    String query = '',
    int limit = 30,
  });

  Future<Result<Page<Patient>>> directoryPage({
    String query = '',
    PageRequest page = const PageRequest(),
  });

  Future<Result<void>> updateProfile(Patient patient);

  Future<Result<List<FamilyMember>>> familyMembers(String patientId);

  Future<Result<void>> addFamilyMember(String patientId, FamilyMember member);

  Future<Result<void>> updateFamilyMember(
    String patientId,
    FamilyMember member,
  );

  Future<Result<void>> removeFamilyMember(String patientId, String memberId);

  Future<Result<String>> ensureDependentRecord({
    required String guardianId,
    required String memberId,
  });
}

class ClinicFacility {
  const ClinicFacility({required this.name, this.address});
  final String name;
  final String? address;
}

abstract interface class DepartmentRepository {
  Future<Result<List<Department>>> all();

  Future<Result<ClinicFacility>> facility();

  Future<Result<Department>> byId(String id);

  Future<Result<void>> upsert(Department department);

  Future<Result<void>> delete(String id);
}
