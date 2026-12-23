import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';
import '../models/exam.dart';

class ExamRepository {
  ExamRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('exams');

  /// Every exam of one university, earliest first.
  Stream<List<Exam>> watchForUniversity(String universityId) {
    return _col.where('universityId', isEqualTo: universityId).snapshots().map((
      snap,
    ) {
      final list = snap.docs.map((d) => Exam.fromMap(d.id, d.data())).toList();
      list.sort((a, b) => a.startsAt.compareTo(b.startsAt));
      return list;
    });
  }

  /// Creates the exam when [exam] has no id yet, otherwise updates it.
  Future<void> save(Exam exam) async {
    try {
      if (exam.id.isEmpty) {
        await _col.add({
          ...exam.toMap(),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await _col.doc(exam.id).update({
          ...exam.toMap(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  Future<void> delete(String examId) async {
    try {
      await _col.doc(examId).delete();
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  String _message(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'The database rejected this request. Publish the latest firestore.rules. Only the university admin can change the exam schedule.';
      case 'unavailable':
        return "Can't reach the server. Check your connection and try again.";
      default:
        return 'Database error (${e.code}). Please try again.';
    }
  }
}

final examRepositoryProvider = Provider<ExamRepository>((ref) {
  return ExamRepository(ref.watch(firestoreProvider));
});
