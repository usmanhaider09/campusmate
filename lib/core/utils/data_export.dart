import 'dart:convert';

import '../../data/models/assignment.dart';
import '../../data/models/attendance_record.dart';
import '../../data/models/course.dart';
import '../../data/models/grade_record.dart';
import '../../data/models/user_profile.dart';
import '../constants/app_config.dart';

/// A readable JSON copy of everything the student has stored.
/// Every date is plain text, so the result can be pasted anywhere.
String buildExportJson({
  required UserProfile profile,
  required List<Course> courses,
  required List<Assignment> assignments,
  required List<AttendanceRecord> attendance,
  required List<GradeRecord> grades,
  required DateTime exportedAt,
}) {
  String? iso(DateTime? d) => d?.toIso8601String();

  final data = <String, dynamic>{
    'app': AppConfig.appName,
    'exportedAt': exportedAt.toIso8601String(),
    'profile': {
      'name': profile.name,
      'email': profile.email,
      'role': profile.role.value,
      'department': profile.department,
      'batch': profile.batch,
      'studentId': profile.studentId,
      'universityId': profile.universityId,
    },
    'courses': [for (final c in courses) c.toMap()],
    'assignments': [
      for (final a in assignments)
        {
          'title': a.title,
          'description': a.description,
          'courseId': a.courseId,
          'dueAt': a.dueAt.toIso8601String(),
          'priority': a.priority.value,
          'isCompleted': a.isCompleted,
          'completedAt': iso(a.completedAt),
          'reminderAt': iso(a.reminderAt),
        },
    ],
    'attendance': [
      for (final r in attendance)
        {
          'courseId': r.courseId,
          'date': dateKeyOf(r.date),
          'status': r.status.value,
          'note': r.note,
        },
    ],
    'grades': [for (final g in grades) g.toMap()],
  };

  return const JsonEncoder.withIndent('  ').convert(data);
}
