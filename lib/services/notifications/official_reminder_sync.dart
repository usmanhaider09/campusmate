import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/official_reminder_plan.dart';
import 'notification_service.dart';

/// Keeps the phone's scheduled reminders for teacher assignments equal to
/// the plan. Reminders that are no longer wanted (handed in, deleted) are
/// cancelled, new ones are scheduled. They work when the app is closed.
class OfficialReminderSync {
  OfficialReminderSync(this._prefs);

  final SharedPreferences _prefs;

  static const _idsKey = 'official_reminder_ids';
  static const _askedKey = 'official_reminders_permission_asked';

  // Runs one sync at a time, in order.
  static Future<void> _queue = Future.value();

  Future<void> sync(List<ReminderPlan> plans) {
    _queue = _queue.then((_) => _run(plans)).catchError((Object _) {});
    return _queue;
  }

  /// Removes every reminder this class scheduled (for example on sign out).
  Future<void> cancelAll() => sync(const []);

  Future<void> _run(List<ReminderPlan> plans) async {
    final service = NotificationService.instance;
    await service.init();

    final previous = (_prefs.getStringList(_idsKey) ?? const <String>[])
        .map(int.tryParse)
        .whereType<int>()
        .toSet();
    final wanted = {for (final p in plans) p.id};

    for (final id in previous.difference(wanted)) {
      await service.cancel(id);
    }

    if (plans.isEmpty) {
      await _prefs.setStringList(_idsKey, const <String>[]);
      return;
    }

    // Ask for permission once. After that, never nag.
    if (_prefs.getBool(_askedKey) != true) {
      await _prefs.setBool(_askedKey, true);
      await service.requestPermission();
    }
    if (!await service.canNotify()) return;

    final scheduled = <int>[];
    for (final p in plans) {
      final result = await service.scheduleQuiet(
        id: p.id,
        title: p.title,
        body: p.body,
        when: p.when,
      );
      if (result == ReminderResult.scheduled) scheduled.add(p.id);
    }
    await _prefs.setStringList(_idsKey, [for (final id in scheduled) '$id']);
  }
}
