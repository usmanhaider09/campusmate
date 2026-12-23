import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/official_attendance.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/master_course.dart';
import '../../../data/repositories/course_records_repository.dart';
import '../../auth/auth_controller.dart';
import '../university/university_providers.dart';

final _myOfficialAttendanceProvider = StreamProvider.autoDispose
    .family<List<MyAttendance>, String>((ref, courseId) {
      final uid = ref.watch(authControllerProvider.select((s) => s.user?.uid));
      if (uid == null) return Stream.value(const <MyAttendance>[]);
      return ref
          .watch(courseRecordsRepositoryProvider)
          .watchMyAttendance(courseId, uid);
    });

/// A joined university course with this student's official attendance.
class OfficialAttendanceCourse {
  const OfficialAttendanceCourse(this.course, this.records);

  final MasterCourse course;
  final List<AttendanceRecord> records;
}

/// Every joined university course with the student's official attendance.
/// A course appears once its attendance has loaded (an empty list means the
/// teacher has not marked anything yet).
final officialAttendanceProvider =
    Provider.autoDispose<List<OfficialAttendanceCourse>>((ref) {
      final ids = ref.watch(myCourseIdsProvider).value ?? const <String>{};
      final catalogue =
          ref.watch(universityCoursesProvider).value ?? const <MasterCourse>[];

      final out = <OfficialAttendanceCourse>[];
      for (final course in catalogue) {
        if (!ids.contains(course.id) || !course.isActive) continue;
        final days = ref.watch(_myOfficialAttendanceProvider(course.id));
        if (!days.hasValue) continue;
        out.add(
          OfficialAttendanceCourse(
            course,
            officialAttendanceRecords(course.id, days.value!),
          ),
        );
      }
      return out;
    });
