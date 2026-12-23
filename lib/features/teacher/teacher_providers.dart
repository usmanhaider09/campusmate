import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/course_content.dart';
import '../../data/models/master_course.dart';
import '../../data/repositories/course_content_repository.dart';
import '../../data/repositories/master_course_repository.dart';
import '../auth/auth_controller.dart';
import '../../data/models/enrollment.dart';
import '../../data/repositories/enrollment_repository.dart';

/// The courses an admin assigned to the signed-in teacher.
final myCoursesProvider = StreamProvider.autoDispose<List<MasterCourse>>((ref) {
  final user = ref.watch(authControllerProvider).user;
  final uni = user?.universityId;
  if (user == null || uni == null) {
    return Stream.value(const <MasterCourse>[]);
  }
  return ref
      .watch(masterCourseRepositoryProvider)
      .watchForTeacher(user.uid, uni);
});

final announcementsProvider = StreamProvider.autoDispose
    .family<List<Announcement>, String>((ref, courseId) {
      return ref
          .watch(courseContentRepositoryProvider)
          .watchAnnouncements(courseId);
    });

final courseAssignmentsProvider = StreamProvider.autoDispose
    .family<List<CourseAssignment>, String>((ref, courseId) {
      return ref
          .watch(courseContentRepositoryProvider)
          .watchAssignments(courseId);
    });

final enrollmentsProvider = StreamProvider.autoDispose
    .family<List<Enrollment>, String>((ref, courseId) {
      return ref.watch(enrollmentRepositoryProvider).watchEnrollments(courseId);
    });

final joinCodeProvider = StreamProvider.autoDispose.family<String?, String>((
  ref,
  courseId,
) {
  return ref.watch(enrollmentRepositoryProvider).watchJoinCode(courseId);
});

/// Finds a course in a loaded list (null while loading or when missing).
MasterCourse? courseById(List<MasterCourse>? courses, String id) {
  if (courses == null) return null;
  for (final c in courses) {
    if (c.id == id) return c;
  }
  return null;
}
