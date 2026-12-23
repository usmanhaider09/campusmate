import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/grading_scales.dart';
import '../../../data/models/grade_record.dart';
import '../../../data/repositories/grade_repository.dart';
import '../../../services/preferences_provider.dart';
import '../../auth/auth_controller.dart';
import 'official_grades.dart';

/// Live list of all of this student's grade records: the ones typed in by
/// hand, plus the grades of university courses, which are worked out from the
/// teacher's marks on the student's own grading scale.
final gradesProvider = StreamProvider<List<GradeRecord>>((ref) {
  final uid = ref.watch(authControllerProvider.select((s) => s.user?.uid));
  if (uid == null) return Stream.value(const <GradeRecord>[]);

  final scale = ref.watch(gradingScaleProvider);
  final official = officialRecords(ref.watch(officialResultsProvider), scale);

  return ref
      .watch(gradeRepositoryProvider)
      .watchAll(uid)
      .map((stored) => mergeOfficial(stored, official));
});

/// Which grading scale the student uses. Saved on this device.
class GradingScaleId extends Notifier<String> {
  static const _key = 'grading_scale';

  @override
  String build() {
    final saved = ref.read(sharedPreferencesProvider).getString(_key);
    return GradingScales.byId(saved).id;
  }

  Future<void> set(String id) async {
    state = id;
    await ref.read(sharedPreferencesProvider).setString(_key, id);
  }
}

final gradingScaleIdProvider = NotifierProvider<GradingScaleId, String>(
  GradingScaleId.new,
);

/// The highest score of the "Custom" scale (any number up to 100).
/// Saved on this device.
class CustomScaleMax extends Notifier<double> {
  static const _key = 'grading_scale_custom_max';

  @override
  double build() {
    final saved = ref.read(sharedPreferencesProvider).getDouble(_key);
    if (saved != null && saved > 0 && saved <= GradingScales.customMaxLimit) {
      return saved;
    }
    return 10;
  }

  Future<void> set(double value) async {
    if (value <= 0 || value > GradingScales.customMaxLimit) return;
    state = value;
    await ref.read(sharedPreferencesProvider).setDouble(_key, value);
  }
}

final customScaleMaxProvider = NotifierProvider<CustomScaleMax, double>(
  CustomScaleMax.new,
);

final gradingScaleProvider = Provider<GradingScale>(
  (ref) => GradingScales.byId(
    ref.watch(gradingScaleIdProvider),
    customMax: ref.watch(customScaleMaxProvider),
  ),
);
