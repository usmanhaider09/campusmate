import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';
import '../models/grade_record.dart';

class GradeRepository {
  GradeRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('grades');

  Stream<List<GradeRecord>> watchAll(String uid) {
    return _col(uid).snapshots().map(
      (snap) =>
          snap.docs.map((d) => GradeRecord.fromMap(d.id, d.data())).toList(),
    );
  }

  /// Creates (empty id) or updates a grade record.
  Future<void> save(String uid, GradeRecord record) async {
    try {
      if (record.id.isEmpty) {
        await _col(uid).add(newGradeDocument(record));
      } else {
        await _col(uid).doc(record.id).update({
          ...record.toMap(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  Future<void> addMany(String uid, List<GradeRecord> records) async {
    try {
      final batch = _db.batch();
      for (final r in records) {
        batch.set(_col(uid).doc(), newGradeDocument(r));
      }
      await batch.commit();
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  Future<void> delete(String uid, String id) async {
    try {
      await _col(uid).doc(id).delete();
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

final gradeRepositoryProvider = Provider<GradeRepository>((ref) {
  return GradeRepository(ref.watch(firestoreProvider));
});
