import 'official_task.dart';
import 'time_format.dart';

/// One phone reminder to schedule.
class ReminderPlan {
  const ReminderPlan({
    required this.id,
    required this.title,
    required this.body,
    required this.when,
  });

  final int id;
  final String title;
  final String body;
  final DateTime when;
}

/// How long before the due time each reminder comes.
const _leads = [Duration(hours: 24), Duration(hours: 2)];

int _fnv(String text) {
  var h = 0x811c9dc5;
  for (final unit in text.codeUnits) {
    h ^= unit;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  return h;
}

/// The same task and reminder always get the same id, so a reminder can be
/// replaced or cancelled later. The range is separate from the ids of the
/// student's own assignment reminders.
int officialReminderId(String taskId, int slot) =>
    0x40000000 + (_fnv('$taskId#$slot') & 0x1FFFFFFF);

/// Works out which reminders the phone should have right now: for each
/// assignment not handed in yet that is due within [horizon], one a day
/// before and one two hours before. Phones keep a limited number of pending
/// reminders (iOS: 64), so only the [maxCount] soonest are planned.
List<ReminderPlan> planOfficialReminders(
  List<OfficialTask> tasks,
  DateTime now, {
  int maxCount = 30,
  Duration horizon = const Duration(days: 14),
}) {
  final plans = <ReminderPlan>[];
  final used = <int>{};

  for (final t in tasks) {
    if (t.isDone) continue;
    final due = t.assignment.dueAt;
    if (!due.isAfter(now) || due.difference(now) > horizon) continue;

    final code = t.courseCode.toUpperCase();
    final time = formatTime(due);

    for (var slot = 0; slot < _leads.length; slot++) {
      final when = due.subtract(_leads[slot]);
      if (!when.isAfter(now)) continue;

      var id = officialReminderId(t.id, slot);
      while (!used.add(id)) {
        id++;
      }
      plans.add(
        ReminderPlan(
          id: id,
          title: t.assignment.title,
          body: slot == 0
              ? '$code is due tomorrow at $time'
              : '$code is due in 2 hours ($time)',
          when: when,
        ),
      );
    }
  }

  plans.sort((a, b) => a.when.compareTo(b.when));
  return plans.take(maxCount).toList();
}
