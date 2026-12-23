import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/university.dart';
import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';
import '../models/enrollment.dart';
import '../models/master_course.dart';
import '../models/user_profile.dart';

/// Join codes and enrollments of university courses.
///
/// * masterCourses/{id}/secrets/joinCode   the current code (teacher/admin only)
/// * courseJoinCodes/{code}                lets a student turn a code into a course
/// * masterCourses/{id}/enrollments/{uid}  the course's student list
/// * users/{uid}/enrollments/{courseId}    the student's own list of joined courses
class EnrollmentRepository {
  EnrollmentRepository(this._db);

  final FirebaseFirestore _db;

  // No 0/O or 1/I/L, so codes are easy to read out loud.
  static const _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  CollectionReference<Map<String, dynamic>> get _codes =>
      _db.collection('courseJoinCodes');

  DocumentReference<Map<String, dynamic>> _secret(String courseId) => _db
      .collection('masterCourses')
      .doc(courseId)
      .collection('secrets')
      .doc('joinCode');

  // ---- Teacher / admin side ----

  Stream<List<Enrollment>> watchEnrollments(String courseId) {
    return _db
        .collection('masterCourses')
        .doc(courseId)
        .collection('enrollments')
        .snapshots()
        .map((snap) {
          final list = snap.docs
              .map((d) => Enrollment.fromMap(d.id, d.data()))
              .toList();

          list.sort(
            (a, b) => a.studentName.toLowerCase().compareTo(
              b.studentName.toLowerCase(),
            ),
          );

          return list;
        });
  }

  Stream<String?> watchJoinCode(String courseId) =>
      _secret(courseId).snapshots().map((s) => s.data()?['code'] as String?);

  /// Creates a new code for the course. The old code stops working.
  Future<String> generateJoinCode(MasterCourse course) async {
    try {
      final rng = Random.secure();
      final oldCode =
          (await _secret(course.id).get()).data()?['code'] as String?;

      String? fresh;

      for (var i = 0; i < 6 && fresh == null; i++) {
        final candidate = List.generate(
          6,
          (_) => _alphabet[rng.nextInt(_alphabet.length)],
        ).join();

        try {
          final snap = await _codes.doc(candidate).get();
          if (!snap.exists) fresh = candidate;
        } on FirebaseException catch (e) {
          // "Permission denied" means the code belongs to another university.
          if (e.code != 'permission-denied') rethrow;
        }
      }

      if (fresh == null) {
        throw const AppException('Could not create a unique code. Try again.');
      }

      final batch = _db.batch();

      if (oldCode != null) {
        final oldSnap = await _codes.doc(oldCode).get();
        if (oldSnap.exists) {
          batch.delete(_codes.doc(oldCode));
        }
      }

      batch.set(_codes.doc(fresh), {
        'courseId': course.id,
        'universityId': course.universityId,
        'createdAt': FieldValue.serverTimestamp(),
      });

      batch.set(_secret(course.id), {
        'code': fresh,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();
      return fresh;
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  /// Removes a student from the course (teacher or admin).
  Future<void> removeStudent(String courseId, String studentUid) async {
    try {
      final batch = _db.batch();

      batch.delete(
        _db
            .collection('masterCourses')
            .doc(courseId)
            .collection('enrollments')
            .doc(studentUid),
      );

      batch.delete(
        _db
            .collection('users')
            .doc(studentUid)
            .collection('enrollments')
            .doc(courseId),
      );

      await batch.commit();
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  // ---- Student side ----

  /// The ids of the courses this student joined.
  Stream<Set<String>> watchMyCourseIds(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('enrollments')
        .snapshots()
        .map((snap) => {for (final d in snap.docs) d.id});
  }

  Future<MasterCourse> joinByCode({
    required String code,
    required UserProfile student,
  }) async {
    final key = code.trim().toUpperCase();

    if (key.length != 6) {
      throw const AppException(
        'Enter the 6-character code your teacher gave you.',
      );
    }

    const notFound = AppException(
      'That code was not found for your university. Check it and try again.',
    );

    var committing = false;

    try {
      final codeSnap = await _codes.doc(key).get();
      final courseId = codeSnap.data()?['courseId'] as String?;

      if (!codeSnap.exists || courseId == null) {
        throw notFound;
      }

      final courseSnap = await _db
          .collection('masterCourses')
          .doc(courseId)
          .get();

      final data = courseSnap.data();

      if (!courseSnap.exists || data == null) {
        throw notFound;
      }

      final course = MasterCourse.fromMap(courseSnap.id, data);

      if (!course.isActive) {
        throw const AppException('This course is not open right now.');
      }

      // Verify that the student's department matches the course.
      await _checkDepartment(student, course);

      final mine = _db
          .collection('users')
          .doc(student.uid)
          .collection('enrollments')
          .doc(courseId);

      if ((await mine.get()).exists) {
        throw AppException('You already joined ${course.code.toUpperCase()}.');
      }

      final batch = _db.batch();

      batch.set(
        _db
            .collection('masterCourses')
            .doc(courseId)
            .collection('enrollments')
            .doc(student.uid),
        {
          'studentName': student.name,
          'studentEmail': student.email,
          'studentNumber': student.studentId,
          'joinCode': key,
          'joinedAt': FieldValue.serverTimestamp(),
        },
      );

      batch.set(mine, {
        'courseId': courseId,
        'universityId': course.universityId,
        'joinedAt': FieldValue.serverTimestamp(),
      });

      committing = true;

      await batch.commit();

      return course;
    } on FirebaseException catch (e) {
      // For a code from another university the database says "denied".
      if (e.code == 'permission-denied' && !committing) {
        throw notFound;
      }

      if (e.code == 'permission-denied' && committing) {
        throw const AppException(
          'You cannot join this course. Your email must be verified and your department must match the course. If you think this is wrong, ask your university admin.',
        );
      }

      throw AppException(_message(e));
    }
  }

  /// A student can only join a course of their own department.
  /// A course with no department is open to everyone.
  Future<void> _checkDepartment(
    UserProfile student,
    MasterCourse course,
  ) async {
    if (course.department.trim().isEmpty) return;

    final uniSnap = await _db
        .collection('universities')
        .doc(course.universityId)
        .get();

    final data = uniSnap.data();

    final uni = data == null ? null : University.fromMap(uniSnap.id, data);

    // "CS" and "Computer Science" are the same department.
    String official(String raw) => uni?.resolveDepartment(raw) ?? raw.trim();

    final wanted = official(course.department);
    final mine = official(student.department);
    final code = course.code.toUpperCase();

    if (mine.isEmpty) {
      throw AppException(
        'Set your department in your profile first. $code is a $wanted course.',
      );
    }

    if (normalizeDepartment(mine) != normalizeDepartment(wanted)) {
      throw AppException(
        '$code is a $wanted course, and your department is $mine. You cannot join it. Check the code with your teacher.',
      );
    }
  }

  Future<void> leave(String courseId, String uid) =>
      removeStudent(courseId, uid);

  String _message(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'The database rejected this request. Publish the latest firestore.rules.';

      case 'unavailable':
        return "Can't reach the server. Check your connection and try again.";

      default:
        return 'Database error (${e.code}). Please try again.';
    }
  }
}

final enrollmentRepositoryProvider = Provider<EnrollmentRepository>((ref) {
  return EnrollmentRepository(ref.watch(firestoreProvider));
});
