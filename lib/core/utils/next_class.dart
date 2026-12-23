import '../../data/models/course.dart';
import 'date_utils.dart';

/// One occurrence of a course's class on a specific date.
class ClassSlot {
  const ClassSlot({
    required this.course,
    required this.start,
    required this.end,
  });

  final Course course;
  final DateTime start;
  final DateTime end;

  bool isOngoing(DateTime now) => !now.isBefore(start) && now.isBefore(end);

  bool hasEnded(DateTime now) => !now.isBefore(end);

  /// 0.0 when the class starts, 1.0 when it ends.
  double progress(DateTime now) {
    final total = end.difference(start).inSeconds;
    if (total <= 0) return 0;
    final done = now.difference(start).inSeconds;
    return (done / total).clamp(0.0, 1.0);
  }
}

/// Classes happening on [day], earliest first.
List<ClassSlot> classesOn(Iterable<Course> courses, DateTime day) {
  final date = DateTime(day.year, day.month, day.day);
  final slots = <ClassSlot>[];
  for (final c in courses) {
    final s = c.startMinutes;
    final e = c.endMinutes;
    if (s == null || e == null || e <= s) continue;
    if (!c.days.contains(date.weekday)) continue;
    slots.add(ClassSlot(
      course: c,
      start: date.add(Duration(minutes: s)),
      end: date.add(Duration(minutes: e)),
    ));
  }
  slots.sort((a, b) => a.start.compareTo(b.start));
  return slots;
}

/// The class happening now, or the next one in the coming week.
ClassSlot? nextClass(Iterable<Course> courses, DateTime now) {
  for (var offset = 0; offset < 8; offset++) {
    final day = DateTime(now.year, now.month, now.day + offset);
    for (final slot in classesOn(courses, day)) {
      if (slot.end.isAfter(now)) return slot;
    }
  }
  return null;
}

/// "Happening now", "in 19 min", "in 2h 30m", "Tomorrow" or a weekday name.
String untilLabel(ClassSlot slot, DateTime now) {
  if (slot.isOngoing(now)) return 'Happening now';

  final dayDiff = DateTime.utc(
    slot.start.year,
    slot.start.month,
    slot.start.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

  if (dayDiff == 0) {
    final mins = slot.start.difference(now).inMinutes;
    if (mins <= 0) return 'Starting now';
    if (mins < 60) return 'in $mins min';
    final h = mins ~/ 60;
    final m = mins % 60;
    return m == 0 ? 'in ${h}h' : 'in ${h}h ${m}m';
  }
  if (dayDiff == 1) return 'Tomorrow';
  return weekdayName(slot.start.weekday);
}