library;

import 'package:flutter/foundation.dart';

import '../enums.dart';
import 'permissions.dart';

@immutable
class Principal {
  const Principal({
    required this.accountId,
    required this.role,
    required this.permissions,
    required this.sessionId,
    required this.authenticatedAt,
  });

  final String accountId;
  final UserRole role;
  final Set<Permission> permissions;

  final String sessionId;

  final DateTime authenticatedAt;

  bool get isPatient => role == UserRole.patient;
  bool get isStaff => role == UserRole.staff;
  bool get isAdmin => role == UserRole.admin;

  bool can(Permission permission) => permissions.contains(permission);

  Principal reauthenticated(DateTime at) => Principal(
    accountId: accountId,
    role: role,
    permissions: permissions,
    sessionId: sessionId,
    authenticatedAt: at,
  );

  @override
  String toString() => 'Principal($accountId, ${role.name}, $sessionId)';
}
