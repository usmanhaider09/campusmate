import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/attendance_record.dart';
import '../../../data/repositories/attendance_repository.dart';
import '../../../services/preferences_provider.dart';
import '../../auth/auth_controller.dart';

/// Live list of all of this student's attendance records.
final attendanceProvider = StreamProvider<List<AttendanceRecord>>((ref) {
  final uid = ref.watch(authControllerProvider.select((s) => s.user?.uid));
  if (uid == null) return Stream.value(const <AttendanceRecord>[]);
  return ref.watch(attendanceRepositoryProvider).watchAll(uid);
});

/// The minimum attendance (in percent) required to stay "safe".
/// Saved on this device.
class AttendanceThreshold extends Notifier<int> {
  static const _key = 'attendance_threshold';
  static const defaultValue = 75;

  @override
  int build() {
    final saved = ref.read(sharedPreferencesProvider).getInt(_key);
    return (saved != null && saved >= 1 && saved <= 100) ? saved : defaultValue;
  }

  Future<void> set(int percent) async {
    state = percent;
    await ref.read(sharedPreferencesProvider).setInt(_key, percent);
  }
}

final attendanceThresholdProvider = NotifierProvider<AttendanceThreshold, int>(
  AttendanceThreshold.new,
);
