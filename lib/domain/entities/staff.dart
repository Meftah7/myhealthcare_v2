library;

import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums.dart';
import 'user.dart';

part 'staff.freezed.dart';

const kDoctorJobTitle = 'Doctor';
const kNurseJobTitle = 'Nurse';

@freezed
abstract class Staff with _$Staff {
  const factory Staff({
    required User user,
    String? specialty,
    String? departmentId,
    String? licenseNo,
    String? jobTitle,
    @Default(PresenceStatus.offShift) PresenceStatus presence,
  }) = _Staff;

  const Staff._();

  String get id => user.id;
  String get fullName => user.fullName;

  StaffRole? get role => StaffRole.parse(jobTitle);

  bool get isNurse => role == StaffRole.nurse;

  bool get isDoctor => role == StaffRole.doctor;

  bool get takesAppointments => role?.takesAppointments ?? false;
}
