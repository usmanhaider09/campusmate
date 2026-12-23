import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';
import '../models/course.dart';

class CourseRepository {
  CourseRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('courses');

  /// Live list of all of this student's courses, sorted by code.
  Stream<List<Course>> watchAll(String uid) {
    return _col(uid).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => Course.fromMap(d.id, d.data()))
          .toList();
      list.sort((a, b) => a.codeKey.compareTo(b.codeKey));
      return list;
    });
  }

  /// Creates the course (empty id) or updates it. Throws [AppException] with
  /// a friendly message if the code is already used in the same semester.
  Future<void> save(String uid, Course course) async {
    final isNew = course.id.isEmpty;
    try {
      final same = await _col(uid)
          .where('semester', isEqualTo: course.semester)
          .where('codeKey', isEqualTo: course.codeKey)
          .get();
      if (same.docs.any((d) => d.id != course.id)) {
        throw AppException(
          'You already have ${course.code.trim()} in ${course.semester}. Use a different course code, or edit the existing course.',
        );
      }

      final data = course.toMap();
      if (isNew) {
        await _col(uid).add({
          ...data,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await _col(uid)
            .doc(course.id)
            .update({...data, 'updatedAt': FieldValue.serverTimestamp()});
      }
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  Future<void> delete(String uid, String courseId) async {
    try {
      final userDoc = _db.collection('users').doc(uid);

      final linkedAssignments = await userDoc
          .collection('assignments')
          .where('courseId', isEqualTo: courseId)
          .get();

      final linkedAttendance = await userDoc
          .collection('attendance')
          .where('courseId', isEqualTo: courseId)
          .get();

      final batch = _db.batch();

      for (final doc in [...linkedAssignments.docs, ...linkedAttendance.docs]) {
        batch.delete(doc.reference);
      }

      batch.delete(_col(uid).doc(courseId));

      await batch.commit();
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  String _message(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'The database rejected this request. Publish the latest firestore.rules in the Firebase console.';
      case 'unavailable':
        return "Can't reach the server. Check your connection and try again.";
      default:
        return 'Database error (${e.code}). Please try again.';
    }
  }
}

final courseRepositoryProvider = Provider<CourseRepository>((ref) {
  return CourseRepository(ref.watch(firestoreProvider));
});
