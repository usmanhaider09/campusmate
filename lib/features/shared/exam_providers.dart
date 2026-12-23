import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/exam.dart';
import '../../data/repositories/exam_repository.dart';
import '../auth/auth_controller.dart';

/// The exam schedule of the signed-in user's university.
final universityExamsProvider = StreamProvider.autoDispose<List<Exam>>((ref) {
  final uni = ref.watch(authControllerProvider).user?.universityId;
  if (uni == null) return Stream.value(const <Exam>[]);
  return ref.watch(examRepositoryProvider).watchForUniversity(uni);
});
