import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/user_role.dart';
import '../../core/utils/student_id.dart';
import '../models/user_profile.dart';

/// One lock document per student ID of a university:
/// studentIds/{universityId}__{id in lowercase}. Because a document id
/// exists only once, two students can never hold the same ID.
class StudentIdLocks {
  StudentIdLocks(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> ref(
    String universityId,
    String studentId,
  ) => _db
      .collection('studentIds')
      .doc(StudentId.lockKey(universityId, studentId));

  /// Adds "create this lock" to a batch.
  void create(
    WriteBatch batch, {
    required String uid,
    required String universityId,
    required String studentId,
  }) {
    batch.set(ref(universityId, studentId), {
      'uid': uid,
      'universityId': universityId,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// True when this lock exists and belongs to [uid].
  Future<bool> isMine(
    DocumentReference<Map<String, dynamic>> lock,
    String uid,
  ) async {
    try {
      final snap = await lock.get();
      return snap.exists && snap.data()?['uid'] == uid;
    } on FirebaseException {
      // Someone else's lock cannot be read: it is not ours.
      return false;
    }
  }

  /// Older accounts have a student ID but no lock yet. Creates it (and
  /// cleans the ID into its canonical form). Best effort: it never throws,
  /// and if another student already holds the ID nothing changes.
  Future<UserProfile> ensureForExisting(UserProfile profile) async {
    if (profile.role != UserRole.student) return profile;
    final universityId = profile.universityId;
    if (universityId == null || profile.studentId.isEmpty) return profile;

    final clean = StudentId.normalize(profile.studentId);
    if (!StudentId.isValid(clean)) return profile;

    try {
      final lockRef = ref(universityId, clean);
      final snap = await lockRef.get(); // denied if it is someone else's
      final mine = snap.exists && snap.data()?['uid'] == profile.uid;
      if (snap.exists && !mine) return profile;
      if (mine && clean == profile.studentId) return profile;

      final batch = _db.batch();
      if (!snap.exists) {
        create(
          batch,
          uid: profile.uid,
          universityId: universityId,
          studentId: clean,
        );
      }
      if (clean != profile.studentId) {
        batch.update(_db.collection('users').doc(profile.uid), {
          'studentId': clean,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
      return profile.copyWith(studentId: clean);
    } on FirebaseException {
      return profile;
    }
  }
}
