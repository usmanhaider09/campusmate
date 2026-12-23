import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';
import '../models/course_content.dart';

/// Announcements and official assignments of a university course. They live
/// under masterCourses/{courseId}/announcements and /assignments.
class CourseContentRepository {
  CourseContentRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _announcements(String courseId) =>
      _db.collection('masterCourses').doc(courseId).collection('announcements');

  CollectionReference<Map<String, dynamic>> _assignments(String courseId) =>
      _db.collection('masterCourses').doc(courseId).collection('assignments');

  // ---- Announcements ----

  Stream<List<Announcement>> watchAnnouncements(String courseId) {
    return _announcements(courseId).snapshots().map((snap) {
      final now = DateTime.now();
      final list = snap.docs
          .map((d) => Announcement.fromMap(courseId, d.id, d.data()))
          .toList();
      // Newest first; a just-posted one has no server time yet.
      list.sort((a, b) => (b.createdAt ?? now).compareTo(a.createdAt ?? now));
      return list;
    });
  }

  Future<void> postAnnouncement({
    required String courseId,
    required String title,
    required String body,
    required String authorId,
    required String authorName,
  }) async {
    try {
      await _announcements(courseId).add({
        'title': title,
        'body': body,
        'authorId': authorId,
        'authorName': authorName,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  Future<void> deleteAnnouncement(String courseId, String id) async {
    try {
      await _announcements(courseId).doc(id).delete();
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  // ---- Official assignments ----

  Stream<List<CourseAssignment>> watchAssignments(String courseId) {
    return _assignments(courseId).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => CourseAssignment.fromMap(courseId, d.id, d.data()))
          .toList();
      list.sort((a, b) => a.dueAt.compareTo(b.dueAt));
      return list;
    });
  }

  /// Publishes a new assignment (empty [id]) or updates an existing one.
  Future<void> saveAssignment({
    required String courseId,
    required String id,
    required String title,
    required String description,
    required DateTime dueAt,
    required String authorId,
    String attachmentUrl = '',
    double? maxMarks,
  }) async {
    try {
      final data = {
        'title': title,
        'description': description,
        'dueAt': Timestamp.fromDate(dueAt),
        'attachmentUrl': attachmentUrl,
        'maxMarks': maxMarks,
        'authorId': authorId,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (id.isEmpty) {
        await _assignments(courseId)
            .add({...data, 'createdAt': FieldValue.serverTimestamp()});
      } else {
        await _assignments(courseId).doc(id).update(data);
      }
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  /// Sets the total marks of an assignment (so it can count in the course
  /// total).
  Future<void> setAssignmentMaxMarks(
    String courseId,
    String id,
    double maxMarks,
  ) async {
    try {
      await _assignments(courseId).doc(id).update({'maxMarks': maxMarks});
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  /// Deletes the assignment together with every student's hand-in for it.
  Future<void> deleteAssignment(String courseId, String id) async {
    try {
      final ref = _assignments(courseId).doc(id);
      final subs = await ref.collection('submissions').get();
      final batch = _db.batch();
      for (final d in subs.docs) {
        batch.delete(d.reference);
      }
      batch.delete(ref);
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

final courseContentRepositoryProvider = Provider<CourseContentRepository>((
  ref,
) {
  return CourseContentRepository(ref.watch(firestoreProvider));
});
