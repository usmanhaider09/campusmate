import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/master_course.dart';
import '../../../data/repositories/enrollment_repository.dart';
import '../../../data/repositories/master_course_repository.dart';
import '../../auth/auth_controller.dart';

/// Ids of the university courses the signed-in student joined.
final myCourseIdsProvider = StreamProvider.autoDispose<Set<String>>((ref) {
  final uid = ref.watch(authControllerProvider).user?.uid;
  if (uid == null) return Stream.value(const <String>{});
  return ref.watch(enrollmentRepositoryProvider).watchMyCourseIds(uid);
});

/// All courses of the student's university (a course catalogue).
final universityCoursesProvider =
    StreamProvider.autoDispose<List<MasterCourse>>((ref) {
      final uni = ref.watch(authControllerProvider).user?.universityId;
      if (uni == null) return Stream.value(const <MasterCourse>[]);
      return ref.watch(masterCourseRepositoryProvider).watchForUniversity(uni);
    });
