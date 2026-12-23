import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/university.dart';
import '../../data/repositories/university_repository.dart';
import '../auth/auth_controller.dart';

/// The signed-in user's own university, live: when the admin changes the
/// department list, it updates here at once.
final liveUniversityProvider = StreamProvider.autoDispose<University?>((ref) {
  final id = ref.watch(
    authControllerProvider.select((s) => s.user?.universityId),
  );
  if (id == null) return Stream.value(null);
  return ref.watch(universityRepositoryProvider).watchOne(id);
});