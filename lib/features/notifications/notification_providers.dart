import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/notification_builder.dart';
import '../../data/models/app_notification.dart';
import '../../services/notifications/notification_service.dart';
import '../../services/preferences_provider.dart';
import '../student/assignments/assignment_providers.dart';
import '../student/attendance/attendance_providers.dart';
import '../student/courses/course_providers.dart';
import '../student/assignments/official_tasks_provider.dart';

/// Ticks every minute so "starts in 19 min" and overdue alerts stay fresh.
final clockProvider = StreamProvider<DateTime>(
  (ref) => Stream.periodic(const Duration(minutes: 1), (_) => DateTime.now()),
);

/// Which kinds of alerts to show. Saved on this device.
class NotificationPrefsController extends Notifier<NotificationPrefs> {
  static const _assignmentsKey = 'notif_assignments';
  static const _classesKey = 'notif_classes';
  static const _attendanceKey = 'notif_attendance';

  @override
  NotificationPrefs build() {
    final p = ref.read(sharedPreferencesProvider);
    return NotificationPrefs(
      assignments: p.getBool(_assignmentsKey) ?? true,
      classes: p.getBool(_classesKey) ?? true,
      attendance: p.getBool(_attendanceKey) ?? true,
    );
  }

  Future<void> set(NotificationCategory category, bool value) async {
    final p = ref.read(sharedPreferencesProvider);

    switch (category) {
      case NotificationCategory.assignments:
        state = state.copyWith(assignments: value);
        await p.setBool(_assignmentsKey, value);

      case NotificationCategory.classes:
        state = state.copyWith(classes: value);
        await p.setBool(_classesKey, value);

      case NotificationCategory.attendance:
        state = state.copyWith(attendance: value);
        await p.setBool(_attendanceKey, value);
    }
  }
}

final notificationPrefsProvider =
    NotifierProvider<NotificationPrefsController, NotificationPrefs>(
      NotificationPrefsController.new,
    );

class NotificationStateData {
  const NotificationStateData({this.read = const [], this.cleared = const []});

  final List<String> read;
  final List<String> cleared;

  bool isRead(String id) => read.contains(id);
}

/// Remembers which alerts were read or cleared. Saved on this device.
class NotificationStateController extends Notifier<NotificationStateData> {
  static const _readKey = 'notif_read';
  static const _clearedKey = 'notif_cleared';
  static const _max = 300;

  @override
  NotificationStateData build() {
    final p = ref.read(sharedPreferencesProvider);
    return NotificationStateData(
      read: p.getStringList(_readKey) ?? const [],
      cleared: p.getStringList(_clearedKey) ?? const [],
    );
  }

  List<String> _merge(List<String> list, Iterable<String> add) {
    final out = [...list];

    for (final id in add) {
      if (!out.contains(id)) out.add(id);
    }

    return out.length > _max ? out.sublist(out.length - _max) : out;
  }

  Future<void> _save(NotificationStateData next) async {
    state = next;

    final p = ref.read(sharedPreferencesProvider);
    await p.setStringList(_readKey, next.read);
    await p.setStringList(_clearedKey, next.cleared);
  }

  Future<void> markRead(Iterable<String> ids) => _save(
    NotificationStateData(
      read: _merge(state.read, ids),
      cleared: state.cleared,
    ),
  );

  Future<void> clear(Iterable<String> ids) => _save(
    NotificationStateData(
      read: _merge(state.read, ids),
      cleared: _merge(state.cleared, ids),
    ),
  );

  Future<void> restore(Iterable<String> ids) {
    final back = ids.toSet();

    return _save(
      NotificationStateData(
        read: state.read,
        cleared: state.cleared.where((id) => !back.contains(id)).toList(),
      ),
    );
  }
}

final notificationStateProvider =
    NotifierProvider<NotificationStateController, NotificationStateData>(
      NotificationStateController.new,
    );

/// Every alert that applies right now, worked out from real data.
final allNotificationsProvider = Provider<List<AppNotification>>((ref) {
  final now = ref.watch(clockProvider).value ?? DateTime.now();

  return buildNotifications(
    now: now,
    semester: ref.watch(selectedSemesterProvider),
    assignments: ref.watch(assignmentsProvider).value ?? const [],
    officialTasks: ref.watch(officialTasksProvider),
    courses: ref.watch(coursesProvider).value ?? const [],
    records: ref.watch(attendanceProvider).value ?? const [],
    threshold: ref.watch(attendanceThresholdProvider),
    prefs: ref.watch(notificationPrefsProvider),
  );
});

/// The alerts the student has not cleared.
final visibleNotificationsProvider = Provider<List<AppNotification>>((ref) {
  final all = ref.watch(allNotificationsProvider);
  final cleared = ref.watch(notificationStateProvider).cleared.toSet();

  return all.where((n) => !cleared.contains(n.id)).toList();
});

final unreadCountProvider = Provider<int>((ref) {
  final items = ref.watch(visibleNotificationsProvider);
  final state = ref.watch(notificationStateProvider);

  return items.where((n) => !state.isRead(n.id)).length;
});

/// Whether the phone allows notifications (Android). Null if unknown.
final devicePermissionProvider = FutureProvider.autoDispose<bool?>(
  (ref) => NotificationService.instance.notificationsEnabled(),
);
