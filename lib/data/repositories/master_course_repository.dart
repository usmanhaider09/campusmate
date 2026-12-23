import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';
import '../models/master_course.dart';

class MasterCourseRepository {
  MasterCourseRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('masterCourses');

  Stream<List<MasterCourse>> watchForUniversity(String universityId) {
    return _col.where('universityId', isEqualTo: universityId).snapshots().map((
      snap,
    ) {
      final list = snap.docs
          .map((d) => MasterCourse.fromMap(d.id, d.data()))
          .toList();

      list.sort((a, b) {
        final bySemester = b.semester.compareTo(a.semester);
        return bySemester != 0
            ? bySemester
            : a.code.toLowerCase().compareTo(b.code.toLowerCase());
      });

      return list;
    });
  }

  /// The courses an admin assigned to this teacher.
  Stream<List<MasterCourse>> watchForTeacher(
    String teacherId,
    String universityId,
  ) {
    return _col
        .where('universityId', isEqualTo: universityId)
        .where('teacherId', isEqualTo: teacherId)
        .snapshots()
        .map((snap) {
          final list = snap.docs
              .map((d) => MasterCourse.fromMap(d.id, d.data()))
              .where((c) => c.isActive)
              .toList();

          list.sort((a, b) {
            final bySemester = b.semester.compareTo(a.semester);
            return bySemester != 0
                ? bySemester
                : a.code.toLowerCase().compareTo(b.code.toLowerCase());
          });

          return list;
        });
  }

  /// Creates the course (empty [MasterCourse.id]) or updates it.
  Future<void> save(MasterCourse course) async {
    try {
      final dup = await _col
          .where('universityId', isEqualTo: course.universityId)
          .where('semester', isEqualTo: course.semester)
          .where('codeKey', isEqualTo: course.codeKey)
          .get();

      final clash = dup.docs.any((d) => d.id != course.id);

      if (clash) {
        throw AppException(
          '${course.codeKey} already exists in ${course.semester}. Use a different code, or edit the existing course.',
        );
      }

      if (course.id.isEmpty) {
        await _col.add({
          ...course.toMap(),
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await _col.doc(course.id).update(course.toMap());
      }
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  /// Changes only the teacher of a course (quick assign from the list).
  Future<void> assignTeacher(
    String courseId, {
    required String? teacherId,
    required String teacherName,
  }) async {
    try {
      await _col.doc(courseId).update({
        'teacherId': teacherId,
        'teacherName': teacherId == null ? '' : teacherName,
      });
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  String _message(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'The database rejected this request. Publish the latest firestore.rules, and check that the chosen teacher belongs to your university.';
      case 'unavailable':
        return "Can't reach the server. Check your connection and try again.";
      default:
        return 'Database error (${e.code}). Please try again.';
    }
  }
}

final masterCourseRepositoryProvider = Provider<MasterCourseRepository>((ref) {
  return MasterCourseRepository(ref.watch(firestoreProvider));
});
