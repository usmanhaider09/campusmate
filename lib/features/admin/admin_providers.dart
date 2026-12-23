import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/master_course.dart';
import '../../data/models/user_profile.dart';
import '../../data/repositories/master_course_repository.dart';
import '../../data/repositories/university_users_repository.dart';
import '../auth/auth_controller.dart';

/// Everyone in the signed-in admin's university (profiles only).
final universityUsersProvider = StreamProvider.autoDispose<List<UserProfile>>((
  ref,
) {
  final uni = ref.watch(authControllerProvider).user?.universityId;
  if (uni == null) return Stream.value(const <UserProfile>[]);
  return ref.watch(universityUsersRepositoryProvider).watchUsers(uni);
});

/// The university's master courses.
final masterCoursesProvider = StreamProvider.autoDispose<List<MasterCourse>>((
  ref,
) {
  final uni = ref.watch(authControllerProvider).user?.universityId;
  if (uni == null) return Stream.value(const <MasterCourse>[]);
  return ref.watch(masterCourseRepositoryProvider).watchForUniversity(uni);
});
