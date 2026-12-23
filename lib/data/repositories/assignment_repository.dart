import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';
import '../models/assignment.dart';

class AssignmentRepository {
  AssignmentRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('assignments');

  Stream<List<Assignment>> watchAll(String uid) {
    return _col(uid).snapshots().map(
          (snap) => snap.docs
              .map((d) => Assignment.fromMap(d.id, d.data()))
              .toList(),
        );
  }

  /// Creates (empty id) or updates the assignment and returns it with its id.
  Future<Assignment> save(String uid, Assignment a) async {
    try {
      if (a.id.isEmpty) {
        final ref = await _col(uid).add({
          ...a.toMap(),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return a.copyWith(id: ref.id);
      }
      await _col(uid).doc(a.id).update({
        ...a.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return a;
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  Future<void> setCompleted(String uid, String id, bool done) async {
    try {
      await _col(uid).doc(id).update({
        'isCompleted': done,
        'completedAt': done ? Timestamp.now() : null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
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

final assignmentRepositoryProvider = Provider<AssignmentRepository>((ref) {
  return AssignmentRepository(ref.watch(firestoreProvider));
});