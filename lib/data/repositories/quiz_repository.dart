import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';
import '../models/quiz.dart';

/// Quizzes and quiz marks. They live under
/// masterCourses/{courseId}/quizzes/{quizId}/results/{studentUid}.
class QuizRepository {
  QuizRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _quizzes(String courseId) =>
      _db.collection('masterCourses').doc(courseId).collection('quizzes');

  CollectionReference<Map<String, dynamic>> _results(
    String courseId,
    String quizId,
  ) => _quizzes(courseId).doc(quizId).collection('results');

  /// Newest quiz first.
  Stream<List<Quiz>> watchQuizzes(String courseId) {
    return _quizzes(courseId).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => Quiz.fromMap(courseId, d.id, d.data()))
          .toList();
      list.sort((a, b) => b.date.compareTo(a.date));
      return list;
    });
  }

  /// Creates a quiz (empty [id]) or updates an existing one.
  Future<void> saveQuiz({
    required String courseId,
    required String id,
    required String title,
    required DateTime date,
    required double maxMarks,
    required String authorId,
    String kind = 'quiz',
  }) async {
    try {
      final data = {
        'title': title,
        'date': Timestamp.fromDate(date),
        'maxMarks': maxMarks,
        'kind': kind,
        'authorId': authorId,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (id.isEmpty) {
        await _quizzes(courseId)
            .add({...data, 'createdAt': FieldValue.serverTimestamp()});
      } else {
        await _quizzes(courseId).doc(id).update(data);
      }
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  /// Creates or changes the midterm or final paper of a course. [kind] is
  /// 'midterm' or 'final' and is also the document id, so a course can only
  /// ever have one of each.
  Future<void> savePaper({
    required String courseId,
    required String kind,
    required DateTime date,
    required double maxMarks,
    required String authorId,
  }) async {
    try {
      await _quizzes(courseId).doc(kind).set({
        'title': kind == 'midterm' ? 'Midterm paper' : 'Final paper',
        'date': Timestamp.fromDate(date),
        'maxMarks': maxMarks,
        'kind': kind,
        'authorId': authorId,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  /// Deletes the quiz together with every student's marks in it.
  Future<void> deleteQuiz(String courseId, String quizId) async {
    try {
      final results = await _results(courseId, quizId).get();
      final batch = _db.batch();
      for (final d in results.docs) {
        batch.delete(d.reference);
      }
      batch.delete(_quizzes(courseId).doc(quizId));
      await batch.commit();
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  /// Everyone's marks in one quiz (the teacher's view).
  Stream<List<QuizResult>> watchResults(String courseId, String quizId) {
    return _results(courseId, quizId).snapshots().map(
      (snap) =>
          snap.docs.map((d) => QuizResult.fromMap(d.id, d.data())).toList(),
    );
  }

  /// One student's own marks in a quiz (null until entered).
  Stream<QuizResult?> watchMyResult(
    String courseId,
    String quizId,
    String uid,
  ) {
    return _results(courseId, quizId).doc(uid).snapshots().map((snap) {
      final data = snap.data();
      if (!snap.exists || data == null) return null;
      return QuizResult.fromMap(uid, data);
    });
  }

  /// Saves the marks of a whole class at once. A student whose value is null
  /// has no marks: their old marks (if any) are removed.
  /// Saves the marks of a whole class at once. A student in [absent] gets
  /// 0 marks. A student whose value is null (and who is not absent) has no
  /// marks: their old marks, if any, are removed.
  Future<void> saveResults({
    required String courseId,
    required String quizId,
    required Map<String, double?> marks,
    required Set<String> absent,
    required Map<String, String> names,
    required String gradedBy,
  }) async {
    try {
      final col = _results(courseId, quizId);
      final batch = _db.batch();
      marks.forEach((uid, value) {
        final isAbsent = absent.contains(uid);
        if (!isAbsent && value == null) {
          batch.delete(col.doc(uid));
        } else {
          batch.set(col.doc(uid), {
            'studentName': names[uid] ?? '',
            'marks': isAbsent ? 0 : value,
            'absent': isAbsent,
            'gradedBy': gradedBy,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      });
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

final quizRepositoryProvider = Provider<QuizRepository>((ref) {
  return QuizRepository(ref.watch(firestoreProvider));
});
