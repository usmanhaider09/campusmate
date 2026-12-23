import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/utils/student_id.dart';
import '../../services/firebase_providers.dart';
import 'student_id_locks.dart';

class UserRepository {
  UserRepository(this._db) : _locks = StudentIdLocks(_db);

  final FirebaseFirestore _db;
  final StudentIdLocks _locks;

  Future<void> setUniversity(String uid, String universityId) async {
    try {
      final userRef = _db.collection('users').doc(uid);
      final data = (await userRef.get()).data() ?? <String, dynamic>{};
      final cleanId = StudentId.normalize((data['studentId'] as String?) ?? '');

      final batch = _db.batch();
      final changes = <String, dynamic>{
        'universityId': universityId,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // A student ID belongs to one university, so choosing the university
      // also locks the ID (if the student already typed one).
      if (cleanId.isNotEmpty && StudentId.isValid(cleanId)) {
        changes['studentId'] = cleanId;
        _locks.create(
          batch,
          uid: uid,
          universityId: universityId,
          studentId: cleanId,
        );
      }
      batch.update(userRef, changes);
      await batch.commit();
    } on FirebaseException catch (e) {
      throw AppException(
        e.code == 'permission-denied'
            ? 'Could not save your university. Your student ID may already be registered there, or the latest firestore.rules are not published.'
            : 'Could not save your university. Please try again.',
      );
    }
  }

  Future<void> updateProfile(
    String uid, {
    required String name,
    required String department,
    required String batch,
    required String studentId,
  }) async {
    final newId = StudentId.normalize(studentId);
    if (newId.isNotEmpty && !StudentId.isValid(newId)) {
      throw const AppException(
        'This student ID looks invalid. Use 4 to 30 letters and numbers.',
      );
    }

    var idChanged = false;
    try {
      final userRef = _db.collection('users').doc(uid);
      final data = (await userRef.get()).data() ?? <String, dynamic>{};
      final universityId = data['universityId'] as String?;
      final oldId = (data['studentId'] as String?) ?? '';

      if (newId.isNotEmpty && universityId == null) {
        throw const AppException('Choose your university first.');
      }

      final writes = _db.batch();
      writes.update(userRef, {
        'name': name,
        'department': department,
        'batch': batch,
        'studentId': newId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      idChanged = newId != oldId;
      if (idChanged && universityId != null) {
        final oldRef = oldId.isEmpty ? null : _locks.ref(universityId, oldId);
        final newRef = newId.isEmpty ? null : _locks.ref(universityId, newId);

        final oldIsMine = oldRef != null && await _locks.isMine(oldRef, uid);
        final samePlace =
            oldRef != null && newRef != null && oldRef.path == newRef.path;

        // Let go of the old ID, then take the new one.
        if (oldIsMine && !samePlace) writes.delete(oldRef);
        if (newRef != null && !(oldIsMine && samePlace)) {
          _locks.create(
            writes,
            uid: uid,
            universityId: universityId,
            studentId: newId,
          );
        }
      }
      await writes.commit();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw AppException(
          idChanged && newId.isNotEmpty
              ? 'This student ID is already registered at your university. If it is yours, contact your university admin.'
              : 'The database rejected this request. Publish the latest firestore.rules.',
        );
      }
      throw const AppException(
        "Couldn't save your profile. Check your connection and try again.",
      );
    }
  }
}

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository(ref.watch(firestoreProvider));
});
