import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/course.dart';
import '../../../data/models/master_course.dart';
import '../university/university_providers.dart';
import 'course_providers.dart';

/// Ids of official courses in the schedule start with this text.
const officialCoursePrefix = 'official:';

bool isOfficialScheduleCourse(Course c) =>
    c.id.startsWith(officialCoursePrefix);

/// Where tapping this course goes: the university course page for an
/// official course, the personal course page otherwise.
String scheduleCourseRoute(Course c) => isOfficialScheduleCourse(c)
    ? '/student/more/university/${c.id.substring(officialCoursePrefix.length)}'
    : '/student/courses/${c.id}';

extension OfficialCourseSchedule on MasterCourse {
  /// A joined university course in the shape the Home screen and the
  /// timetable already understand.
  Course toScheduleCourse() {
    final colors = AppColors.courseColors;
    final hash = id.codeUnits.fold<int>(0, (a, b) => (a * 31 + b) & 0x7fffffff);
    return Course(
      id: '$officialCoursePrefix$id',
      name: name,
      code: code,
      teacher: teacherName,
      creditHours: creditHours,
      colorValue: colors[hash % colors.length].toARGB32(),
      semester: semester,
      days: days,
      startTime: startTime,
      endTime: endTime,
      room: room,
    );
  }
}

/// The student's own courses plus the university courses they joined.
/// If the student also added the same course by hand (same semester and
/// code), only their own copy is kept, so nothing shows twice.
final scheduleCoursesProvider = Provider<AsyncValue<List<Course>>>((ref) {
  final personal = ref.watch(coursesProvider);
  final ids = ref.watch(myCourseIdsProvider).value ?? const <String>{};
  final catalogue =
      ref.watch(universityCoursesProvider).value ?? const <MasterCourse>[];

  return personal.whenData((mine) {
    final taken = {for (final c in mine) '${c.semester}|${c.codeKey}'};
    final official = [
      for (final m in catalogue)
        if (ids.contains(m.id) && m.isActive) m.toScheduleCourse(),
    ].where((c) => !taken.contains('${c.semester}|${c.codeKey}'));
    return [...mine, ...official];
  });
});
