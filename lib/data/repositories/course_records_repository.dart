import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';

enum OfficialAttendance {
  present,
  absent,
  late;

  static OfficialAttendance? fromValue(String? value) {
    for (final v in OfficialAttendance.values) {
      if (v.name == value) return v;
    }
    return null;
  }
}

/// 12 -> "12", 12.5 -> "12.5"
String formatMarks(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

/// A teacher's official result for one student in one course.
class OfficialGrade {
  const OfficialGrade({
    required this.studentUid,
    required this.studentName,
    this.marks,
    this.outOf = 100,
    this.grade = '',
    this.remarks = '',
  });

  final String studentUid;
  final String studentName;
  final double? marks;
  final double outOf;
  final String grade;
  final String remarks;

  String get summary {
    final parts = <String>[];
    if (grade.isNotEmpty) parts.add(grade);
    if (marks != null) {
      parts.add('${formatMarks(marks!)}/${formatMarks(outOf)}');
    }
    return parts.join(' · ');
  }

  factory OfficialGrade.fromMap(String uid, Map<String, dynamic> data) {
    return OfficialGrade(
      studentUid: uid,
      studentName: (data['studentName'] as String?) ?? '',
      marks: (data['marks'] as num?)?.toDouble(),
      outOf: (data['outOf'] as num?)?.toDouble() ?? 100,
      grade: (data['grade'] as String?) ?? '',
      remarks: (data['remarks'] as String?) ?? '',
    );
  }
}

/// One day of official attendance, as the student sees it.
class MyAttendance {
  const MyAttendance({required this.date, required this.status});

  final DateTime date;
  final OfficialAttendance status;
}

/// Official attendance and grades of a university course.
///
/// * masterCourses/{id}/attendance/{yyyy-MM-dd}          the whole class for
///   one day (teacher and admin only)
/// * masterCourses/{id}/studentAttendance/{uid}_{day}    one student's mark
///   for one day (the student can read their own)
/// * masterCourses/{id}/grades/{studentUid}              one student's result
class CourseRecordsRepository {
  CourseRecordsRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _course(String courseId) =>
      _db.collection('masterCourses').doc(courseId);

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  // ---- Attendance (teacher side) ----

  /// What was already saved for [day] (empty if nothing yet).
  Future<Map<String, OfficialAttendance>> loadAttendance(
    String courseId,
    DateTime day,
  ) async {
    try {
      final snap = await _course(courseId)
          .collection('attendance')
          .doc(dayKey(day))
          .get();
      final raw = snap.data()?['records'];
      final result = <String, OfficialAttendance>{};
      if (raw is Map) {
        raw.forEach((key, value) {
          final status = OfficialAttendance.fromValue(
            value is String ? value : null,
          );
          if (status != null) result['$key'] = status;
        });
      }
      return result;
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  Future<void> saveAttendance({
    required String courseId,
    required DateTime day,
    required Map<String, OfficialAttendance> marks,
    required String markedBy,
  }) async {
    try {
      final key = dayKey(day);
      final dayRef = _course(courseId).collection('attendance').doc(key);
      final mirror = _course(courseId).collection('studentAttendance');

      // Students who had a mark before but not now: remove their entry.
      final previous = await dayRef.get();
      final oldRecords = previous.data()?['records'];
      final oldUids = <String>{
        if (oldRecords is Map) ...oldRecords.keys.map((k) => '$k'),
      };

      final batch = _db.batch();
      batch.set(dayRef, {
        'date': key,
        'records': {for (final e in marks.entries) e.key: e.value.name},
        'markedBy': markedBy,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      for (final e in marks.entries) {
        batch.set(mirror.doc('${e.key}_$key'), {
          'studentUid': e.key,
          'date': key,
          'status': e.value.name,
          'markedBy': markedBy,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      for (final uid in oldUids.difference(marks.keys.toSet())) {
        batch.delete(mirror.doc('${uid}_$key'));
      }
      await batch.commit();
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  // ---- Attendance and grade (student side) ----

  /// The signed-in student's own attendance in one course, newest first.
  Stream<List<MyAttendance>> watchMyAttendance(String courseId, String uid) {
    return _course(courseId)
        .collection('studentAttendance')
        .where('studentUid', isEqualTo: uid)
        .snapshots()
        .map((snap) {
          final list = <MyAttendance>[];
          for (final d in snap.docs) {
            final data = d.data();
            final date = DateTime.tryParse((data['date'] as String?) ?? '');
            final status = OfficialAttendance.fromValue(
              data['status'] as String?,
            );
            if (date != null && status != null) {
              list.add(MyAttendance(date: date, status: status));
            }
          }
          list.sort((a, b) => b.date.compareTo(a.date));
          return list;
        });
  }

  /// The signed-in student's own grade in one course (null until entered).
  Stream<OfficialGrade?> watchMyGrade(String courseId, String uid) {
    return _course(courseId)
        .collection('grades')
        .doc(uid)
        .snapshots()
        .map((snap) {
          final data = snap.data();
          if (!snap.exists || data == null) return null;
          return OfficialGrade.fromMap(uid, data);
        });
  }

  // ---- Grades (teacher side) ----

  Stream<List<OfficialGrade>> watchGrades(String courseId) {
    return _course(courseId).collection('grades').snapshots().map((snap) {
      final list = snap.docs
          .map((d) => OfficialGrade.fromMap(d.id, d.data()))
          .toList();
      list.sort(
        (a, b) =>
            a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase()),
      );
      return list;
    });
  }

  Future<void> saveGrade({
    required String courseId,
    required String studentUid,
    required String studentName,
    required double? marks,
    required double outOf,
    required String grade,
    required String remarks,
    required String gradedBy,
  }) async {
    try {
      await _course(courseId).collection('grades').doc(studentUid).set({
        'studentName': studentName,
        'marks': marks,
        'outOf': outOf,
        'grade': grade,
        'remarks': remarks,
        'gradedBy': gradedBy,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  Future<void> deleteGrade(String courseId, String studentUid) async {
    try {
      await _course(courseId).collection('grades').doc(studentUid).delete();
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

final courseRecordsRepositoryProvider = Provider<CourseRecordsRepository>((
  ref,
) {
  return CourseRecordsRepository(ref.watch(firestoreProvider));
});
