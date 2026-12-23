import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/user_role.dart';

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.universityId,
    this.department = '',
    this.batch = '',
    this.studentId = '',
    this.isActive = true,
  });

  final String uid;
  final String name;
  final String email;
  final UserRole role;
  final String? universityId;
  final String department;

  /// The student's admission batch, e.g. "1st batch" or "Batch 2024".
  final String batch;
  final String studentId;
  final bool isActive;

  factory UserProfile.fromMap(String uid, Map<String, dynamic> data) {
    return UserProfile(
      uid: uid,
      name: (data['name'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      role: UserRole.fromValue(data['role'] as String?),
      universityId: data['universityId'] as String?,
      department: (data['department'] as String?) ?? '',
      batch: (data['batch'] as String?) ?? '',
      studentId: (data['studentId'] as String?) ?? '',
      isActive: (data['isActive'] as bool?) ?? true,
    );
  }

  UserProfile copyWith({
    String? universityId,
    String? name,
    String? department,
    String? batch,
    String? studentId,
  }) {
    return UserProfile(
      uid: uid,
      name: name ?? this.name,
      email: email,
      role: role,
      universityId: universityId ?? this.universityId,
      department: department ?? this.department,
      batch: batch ?? this.batch,
      studentId: studentId ?? this.studentId,
      isActive: isActive,
    );
  }

  /// Used only when a profile is first created. New self-registered
  /// accounts are always students; higher roles are granted by admins.
  Map<String, dynamic> toNewDocument() => {
    'name': name,
    'email': email,
    'role': role.value,
    'universityId': universityId,
    'department': department,
    'batch': batch,
    'studentId': studentId,
    'isActive': true,
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  };
}
