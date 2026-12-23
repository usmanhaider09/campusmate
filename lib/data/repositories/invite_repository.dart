import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/user_role.dart';
import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';
import '../models/invite.dart';

class InviteRepository {
  InviteRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('invites');

  List<Invite> _parse(QuerySnapshot<Map<String, dynamic>> snap) {
    final now = DateTime.now();
    final list = snap.docs.map((d) => Invite.fromMap(d.id, d.data())).toList();
    // Newest first; a just-created invite has no server time yet.
    list.sort((a, b) => (b.createdAt ?? now).compareTo(a.createdAt ?? now));
    return list;
  }

  /// Every invite (Super Admin).
  Stream<List<Invite>> watchAll() => _col.snapshots().map(_parse);

  /// Invites for one university (University Admin).
  Stream<List<Invite>> watchForUniversity(String universityId) => _col
      .where('universityId', isEqualTo: universityId)
      .snapshots()
      .map(_parse);

  Future<void> create({
    required String email,
    required UserRole role,
    required String universityId,
    required String invitedBy,
  }) async {
    final key = email.trim().toLowerCase();
    try {
      final ref = _col.doc(key);
      final existing = await ref.get();
      if (existing.exists) {
        final status = InviteStatus.fromValue(
          existing.data()?['status'] as String?,
        );
        if (status == InviteStatus.pending) {
          throw const AppException('This email already has a pending invite.');
        }
        if (status == InviteStatus.claimed) {
          throw const AppException(
            'This person already accepted an invite and has a role.',
          );
        }
      }

      final data = {
        'email': key,
        'role': role.value,
        'universityId': universityId,
        'status': 'pending',
        'invitedBy': invitedBy,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (existing.exists) {
        await ref.update(data);
      } else {
        await ref.set({...data, 'createdAt': FieldValue.serverTimestamp()});
      }
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  Future<void> revoke(String email) async {
    try {
      await _col.doc(email.trim().toLowerCase()).update({
        'status': 'revoked',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  /// Super Admin: fixes a wrong role after the invite was accepted.
  Future<void> changeRole(String email, UserRole role) async {
    if (role != UserRole.teacher && role != UserRole.admin) {
      throw const AppException('Choose Teacher or University Admin.');
    }
    try {
      final inviteRef = _col.doc(email.trim().toLowerCase());
      final uid = (await inviteRef.get()).data()?['claimedBy'] as String?;
      if (uid == null) {
        throw const AppException('This invite has not been accepted yet.');
      }
      final changes = <String, dynamic>{
        'role': role.value,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      final batch = _db.batch()
        ..update(_db.collection('users').doc(uid), changes)
        ..update(inviteRef, changes);
      await batch.commit();
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  String _message(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'The database rejected this request. Publish the latest firestore.rules, and check that your role is allowed to invite this role.';
      case 'unavailable':
        return "Can't reach the server. Check your connection and try again.";
      default:
        return 'Database error (${e.code}). Please try again.';
    }
  }
}

final inviteRepositoryProvider = Provider<InviteRepository>((ref) {
  return InviteRepository(ref.watch(firestoreProvider));
});
