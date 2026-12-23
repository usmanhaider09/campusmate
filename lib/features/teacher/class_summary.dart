import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/course_records_repository.dart';
import '../../services/firebase_providers.dart';

/// One student's attendance and grade in a course, as the teacher sees it.
class StudentSummary {
  const StudentSummary({this.classes = 0, this.attended = 0, this.grade});

  /// Days this student was marked on.
  final int classes;

  /// Days marked present or late.
  final int attended;
  final OfficialGrade? grade;

  /// Whole-number attendance percentage, or null if never marked.
  int? get percent => classes == 0 ? null : (attended * 100 / classes).round();
}

Map<String, OfficialAttendance> _parseRecords(Object? raw) {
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
}

/// Every day of attendance saved for the course (the teacher can read these).
final _attendanceDaysProvider = StreamProvider.autoDispose
    .family<List<Map<String, OfficialAttendance>>, String>((ref, courseId) {
      return ref
          .watch(firestoreProvider)
          .collection('masterCourses')
          .doc(courseId)
          .collection('attendance')
          .snapshots()
          .map(
            (snap) => [for (final d in snap.docs) _parseRecords(d.data()['records'])],
          );
    });

final _classGradesProvider = StreamProvider.autoDispose
    .family<List<OfficialGrade>, String>((ref, courseId) {
      return ref.watch(courseRecordsRepositoryProvider).watchGrades(courseId);
    });

/// student uid -> attendance and grade of that student in this course.
final classSummaryProvider = Provider.autoDispose
    .family<Map<String, StudentSummary>, String>((ref, courseId) {
      final days =
          ref.watch(_attendanceDaysProvider(courseId)).value ??
          const <Map<String, OfficialAttendance>>[];
      final grades =
          ref.watch(_classGradesProvider(courseId)).value ??
          const <OfficialGrade>[];

      final classes = <String, int>{};
      final attended = <String, int>{};
      for (final day in days) {
        for (final e in day.entries) {
          classes[e.key] = (classes[e.key] ?? 0) + 1;
          if (e.value != OfficialAttendance.absent) {
            attended[e.key] = (attended[e.key] ?? 0) + 1;
          }
        }
      }

      final gradeBy = {for (final g in grades) g.studentUid: g};
      final uids = {...classes.keys, ...gradeBy.keys};
      return {
        for (final uid in uids)
          uid: StudentSummary(
            classes: classes[uid] ?? 0,
            attended: attended[uid] ?? 0,
            grade: gradeBy[uid],
          ),
      };
    });