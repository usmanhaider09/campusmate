import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';
import '../models/grading_weights.dart';

/// The weights of a course's total, and publishing the totals as final grades.
class GradingRepository {
  GradingRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _settings(String courseId) => _db
      .collection('masterCourses')
      .doc(courseId)
      .collection('settings')
      .doc('grading');

  /// The weights (all zero until the teacher sets them).
  Stream<GradingWeights> watchWeights(String courseId) {
    return _settings(courseId).snapshots().map((snap) {
      final data = snap.data();
      if (!snap.exists || data == null) return const GradingWeights();
      return GradingWeights.fromMap(data);
    });
  }

  Future<void> saveWeights(
    String courseId,
    GradingWeights weights,
    String teacherUid,
  ) async {
    try {
      await _settings(courseId).set({
        ...weights.toMap(),
        'updatedBy': teacherUid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  /// Saves each student's total (out of 100) as their official final result.
  /// This is what the student's GPA calculator reads.
  Future<void> publishFinalGrades({
    required String courseId,
    required List<({String uid, String name, double marks})> entries,
    required String gradedBy,
  }) async {
    try {
      final col = _db
          .collection('masterCourses')
          .doc(courseId)
          .collection('grades');
      final batch = _db.batch();
      for (final e in entries) {
        batch.set(col.doc(e.uid), {
          'studentName': e.name,
          'marks': e.marks,
          'outOf': 100,
          'grade': '',
          'remarks': 'Calculated from the course total.',
          'gradedBy': gradedBy,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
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

final gradingRepositoryProvider = Provider<GradingRepository>((ref) {
  return GradingRepository(ref.watch(firestoreProvider));
});
