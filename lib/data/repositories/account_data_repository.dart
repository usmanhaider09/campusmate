import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';

/// Bulk actions on a student's own academic data.
class AccountDataRepository {
  AccountDataRepository(this._db);

  final FirebaseFirestore _db;

  static const _collections = ['courses', 'assignments', 'attendance', 'grades'];

  /// Deletes every course, assignment, attendance record and grade of this
  /// student. The account and profile are kept.
  Future<void> deleteAllAcademicData(String uid) async {
    try {
      final userDoc = _db.collection('users').doc(uid);
      for (final name in _collections) {
        final snap = await userDoc.collection(name).get();
        final docs = snap.docs;
        for (var i = 0; i < docs.length; i += 400) {
          final batch = _db.batch();
          for (final d in docs.skip(i).take(400)) {
            batch.delete(d.reference);
          }
          await batch.commit();
        }
      }
    } on FirebaseException catch (e) {
      throw AppException(
        e.code == 'permission-denied'
            ? 'The database rejected this request. Publish the latest firestore.rules.'
            : "Couldn't delete your data. Check your connection and try again.",
      );
    }
  }
}

final accountDataRepositoryProvider = Provider<AccountDataRepository>((ref) {
  return AccountDataRepository(ref.watch(firestoreProvider));
});