import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';
import '../models/assessment.dart';

/// Students' hand-ins for assignments, and the marks teachers give for them.
/// They live under masterCourses/{courseId}/assignments/{id}/submissions/{uid}.
class AssessmentRepository {
  AssessmentRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _subs(
    String courseId,
    String assignmentId,
  ) => _db
      .collection('masterCourses')
      .doc(courseId)
      .collection('assignments')
      .doc(assignmentId)
      .collection('submissions');

  /// Every hand-in for one assignment (the teacher's view).
  Stream<List<Submission>> watchSubmissions(
    String courseId,
    String assignmentId,
  ) {
    return _subs(courseId, assignmentId).snapshots().map(
      (snap) =>
          snap.docs.map((d) => Submission.fromMap(d.id, d.data())).toList(),
    );
  }

  /// One student's own hand-in (null until they hand in).
  Stream<Submission?> watchMySubmission(
    String courseId,
    String assignmentId,
    String uid,
  ) {
    return _subs(courseId, assignmentId).doc(uid).snapshots().map((snap) {
      final data = snap.data();
      if (!snap.exists || data == null) return null;
      return Submission.fromMap(uid, data);
    });
  }

  /// A student hands in (or hands in again) with a link to their file.
  Future<void> submit({
    required String courseId,
    required String assignmentId,
    required String uid,
    required String studentName,
    required String studentNumber,
    required String link,
    required String note,
  }) async {
    try {
      final ref = _subs(courseId, assignmentId).doc(uid);
      final existing = await ref.get();
      if (!existing.exists) {
        await ref.set({
          'studentUid': uid,
          'studentName': studentName,
          'studentNumber': studentNumber,
          'link': link,
          'note': note,
          'submittedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await ref.update({
          'link': link,
          'note': note,
          'submittedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } on FirebaseException catch (e) {
      throw AppException(
        e.code == 'permission-denied'
            ? 'This could not be handed in. Your work may already be marked, or you may have left the course.'
            : _message(e),
      );
    }
  }

  /// The teacher gives marks and feedback. Pass [marks] null to clear them.
  /// [exists] says whether the student already has a hand-in document.
  Future<void> grade({
    required String courseId,
    required String assignmentId,
    required String studentUid,
    required String studentName,
    required String studentNumber,
    required double? marks,
    required String feedback,
    required String gradedBy,
    required bool exists,
  }) async {
    try {
      final ref = _subs(courseId, assignmentId).doc(studentUid);
      if (exists) {
        await ref.update({
          'marks': marks,
          'feedback': feedback,
          'gradedAt': FieldValue.serverTimestamp(),
          'gradedBy': gradedBy,
        });
      } else {
        await ref.set({
          'studentUid': studentUid,
          'studentName': studentName,
          'studentNumber': studentNumber,
          'marks': marks,
          'feedback': feedback,
          'gradedAt': FieldValue.serverTimestamp(),
          'gradedBy': gradedBy,
        });
      }
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  String _message(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'The database rejected this request. Publish the latest firestore.rules, and make sure this course is assigned to you.';
      case 'unavailable':
        return "Can't reach the server. Check your connection and try again.";
      default:
        return 'Database error (${e.code}). Please try again.';
    }
  }
}

final assessmentRepositoryProvider = Provider<AssessmentRepository>((ref) {
  return AssessmentRepository(ref.watch(firestoreProvider));
});
