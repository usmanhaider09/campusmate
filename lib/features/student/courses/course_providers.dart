import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/semester_utils.dart';
import '../../../data/models/course.dart';
import '../../../data/repositories/course_repository.dart';
import '../../../services/preferences_provider.dart';
import '../../auth/auth_controller.dart';

/// Live list of all the signed-in student's courses (every semester).
final coursesProvider = StreamProvider<List<Course>>((ref) {
  final uid = ref.watch(authControllerProvider.select((s) => s.user?.uid));
  if (uid == null) return Stream.value(const <Course>[]);
  return ref.watch(courseRepositoryProvider).watchAll(uid);
});

/// The semester the student is currently looking at. Saved on this device.
class SelectedSemester extends Notifier<String> {
  static const _key = 'selected_semester';

  @override
  String build() {
    final saved = ref.read(sharedPreferencesProvider).getString(_key);
    return (saved != null && saved.trim().isNotEmpty)
        ? saved
        : SemesterUtils.currentLabel();
  }

  void select(String value) {
    state = value;
    ref.read(sharedPreferencesProvider).setString(_key, value);
  }
}

final selectedSemesterProvider = NotifierProvider<SelectedSemester, String>(
  SelectedSemester.new,
);
