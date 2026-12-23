import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/user_role.dart';

enum InviteStatus {
  pending,
  claimed,
  revoked;

  static InviteStatus fromValue(String? value) => InviteStatus.values
      .firstWhere((s) => s.name == value, orElse: () => InviteStatus.pending);
}

/// An invitation for an email address to become a teacher or university
/// admin. The document id is the email in lowercase.
class Invite {
  const Invite({
    required this.email,
    required this.role,
    required this.universityId,
    required this.status,
    this.createdAt,
  });

  final String email;
  final UserRole role;
  final String universityId;
  final InviteStatus status;
  final DateTime? createdAt;

  factory Invite.fromMap(String id, Map<String, dynamic> data) {
    final created = data['createdAt'];
    return Invite(
      email: id,
      role: UserRole.fromValue(data['role'] as String?),
      universityId: (data['universityId'] as String?) ?? '',
      status: InviteStatus.fromValue(data['status'] as String?),
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }
}
