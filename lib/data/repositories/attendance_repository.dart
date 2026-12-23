import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';
import '../models/attendance_record.dart';

class AttendanceRepository {
  AttendanceRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('attendance');

  Stream<List<AttendanceRecord>> watchAll(String uid) {
    return _col(uid).snapshots().map(
      (snap) => snap.docs
          .map((d) => AttendanceRecord.fromMap(d.id, d.data()))
          .toList(),
    );
  }

  /// Creates or replaces the record for this course and date.
  Future<void> save(
    String uid,
    AttendanceRecord record, {
    required bool isNew,
  }) async {
    try {
      await _col(uid).doc(record.id).set({
        ...record.toMap(),
        if (isNew) 'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  Future<void> delete(String uid, String recordId) async {
    try {
      await _col(uid).doc(recordId).delete();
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

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepository(ref.watch(firestoreProvider));
});
