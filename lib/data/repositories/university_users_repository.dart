import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';
import '../models/user_profile.dart';

/// What a university admin can do with the people of their university.
/// Only profile data is visible; a student's courses, attendance and
/// grades stay private to the student.
class UniversityUsersRepository {
  UniversityUsersRepository(this._db);

  final FirebaseFirestore _db;

  Stream<List<UserProfile>> watchUsers(String universityId) {
    return _db
        .collection('users')
        .where('universityId', isEqualTo: universityId)
        .snapshots()
        .map((snap) {
          final list = snap.docs
              .map((d) => UserProfile.fromMap(d.id, d.data()))
              .toList();
          list.sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
          return list;
        });
  }

  Future<void> setActive(String uid, bool isActive) async {
    try {
      await _db.collection('users').doc(uid).update({
        'isActive': isActive,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw AppException(
        e.code == 'permission-denied'
            ? 'The database rejected this request. Publish the latest firestore.rules. Admins can only change students and teachers of their own university.'
            : 'Could not update this account. Please try again.',
      );
    }
  }
}

final universityUsersRepositoryProvider = Provider<UniversityUsersRepository>((
  ref,
) {
  return UniversityUsersRepository(ref.watch(firestoreProvider));
});
