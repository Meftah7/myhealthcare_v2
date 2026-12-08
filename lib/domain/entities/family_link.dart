library;

import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums.dart';

part 'family_link.freezed.dart';

@freezed
abstract class FamilyLink with _$FamilyLink {
  const factory FamilyLink({
    required String id,

    required String ownerPatientId,

    required String viewerPatientId,
    required FamilyLinkPermission permission,
    required FamilyLinkStatus status,
    required DateTime createdAt,
    DateTime? respondedAt,
  }) = _FamilyLink;

  const FamilyLink._();

  bool get isAccepted => status == FamilyLinkStatus.accepted;
  bool get canManage => isAccepted && permission == FamilyLinkPermission.manage;
}
