import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/assignment.dart';
import '../../../data/repositories/assignment_repository.dart';
import '../../auth/auth_controller.dart';

/// Live list of all of this student's assignments.
final assignmentsProvider = StreamProvider<List<Assignment>>((ref) {
  final uid = ref.watch(authControllerProvider.select((s) => s.user?.uid));
  if (uid == null) return Stream.value(const <Assignment>[]);
  return ref.watch(assignmentRepositoryProvider).watchAll(uid);
});
