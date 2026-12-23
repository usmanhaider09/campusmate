import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campusmate/core/constants/user_role.dart';
import 'package:campusmate/data/models/invite.dart';

void main() {
  group('InviteStatus.fromValue', () {
    test('reads the three states', () {
      expect(InviteStatus.fromValue('pending'), InviteStatus.pending);
      expect(InviteStatus.fromValue('claimed'), InviteStatus.claimed);
      expect(InviteStatus.fromValue('revoked'), InviteStatus.revoked);
    });

    test('unknown or missing becomes pending', () {
      expect(InviteStatus.fromValue(null), InviteStatus.pending);
      expect(InviteStatus.fromValue('???'), InviteStatus.pending);
    });
  });

  group('Invite.fromMap', () {
    test('uses the document id as the email', () {
      final invite = Invite.fromMap('alia@uet.edu.pk', {
        'role': 'teacher',
        'universityId': 'uet',
        'status': 'claimed',
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 14, 10, 30)),
      });
      expect(invite.email, 'alia@uet.edu.pk');
      expect(invite.role, UserRole.teacher);
      expect(invite.universityId, 'uet');
      expect(invite.status, InviteStatus.claimed);
      expect(invite.createdAt, DateTime(2026, 12, 14, 10, 30));
    });

    test('a just-created invite has no time yet', () {
      final invite = Invite.fromMap('a@b.co', {
        'role': 'admin',
        'universityId': 'uet',
        'status': 'pending',
      });
      expect(invite.createdAt, isNull);
    });
  });

  group('UserRole', () {
    test('an unknown role is a student, never a higher role', () {
      expect(UserRole.fromValue(null), UserRole.student);
      expect(UserRole.fromValue('owner'), UserRole.student);
    });

    test('every role has its own home path', () {
      expect(UserRole.superAdmin.homePath, '/super-admin');
      expect(UserRole.admin.homePath, '/admin');
      expect(UserRole.teacher.homePath, '/teacher');
      expect(UserRole.student.homePath, '/student');
    });
  });
}
