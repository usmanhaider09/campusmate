import '../../data/models/course.dart';
import 'next_class.dart';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Safe across month ends and daylight saving changes.
DateTime addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

/// The Monday of the week that contains [d].
DateTime mondayOf(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// 45 -> "45 min", 75 -> "1h 15m", 120 -> "2h"
String formatDuration(int minutes) {
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

class ScheduleConflict {
  const ScheduleConflict(this.weekday, this.a, this.b);

  /// 1 = Monday ... 7 = Sunday.
  final int weekday;
  final Course a;
  final Course b;
}

/// Every pair of courses whose class times overlap on the same weekday.
/// Back-to-back classes (one ends exactly when the next starts) are fine.
List<ScheduleConflict> findAllConflicts(Iterable<Course> courses) {
  final scheduled = courses.where((c) => c.hasSchedule).toList();
  final result = <ScheduleConflict>[];

  for (var weekday = 1; weekday <= 7; weekday++) {
    final sameDay = scheduled.where((c) => c.days.contains(weekday)).toList()
      ..sort((x, y) => x.startMinutes!.compareTo(y.startMinutes!));

    for (var i = 0; i < sameDay.length; i++) {
      for (var j = i + 1; j < sameDay.length; j++) {
        final a = sameDay[i];
        final b = sameDay[j];
        // Sorted by start time: once b starts after a ends, so do the rest.
        if (b.startMinutes! >= a.endMinutes!) break;
        result.add(ScheduleConflict(weekday, a, b));
      }
    }
  }
  return result;
}

bool _overlap(ClassSlot x, ClassSlot y) =>
    x.start.isBefore(y.end) && y.start.isBefore(x.end);

/// For each slot: does it overlap any other slot on the same day?
List<bool> overlapFlags(List<ClassSlot> slots) => [
  for (var i = 0; i < slots.length; i++)
    [
      for (var j = 0; j < slots.length; j++)
        if (i != j && _overlap(slots[i], slots[j])) true,
    ].isNotEmpty,
];

/// "CS205, MATH201": the other classes that overlap slot [i].
String overlapNames(List<ClassSlot> slots, int i) => [
  for (var j = 0; j < slots.length; j++)
    if (i != j && _overlap(slots[i], slots[j]))
      slots[j].course.code.toUpperCase(),
].join(', ');

class SlotLane {
  const SlotLane(this.lane, this.laneCount);

  /// Which column this slot sits in (0 = first).
  final int lane;

  /// How many columns its overlapping group needs.
  final int laneCount;
}

/// Splits overlapping classes into side-by-side lanes for the week grid.
/// [slots] must be sorted by start time (as [classesOn] returns them).
List<SlotLane> layoutLanes(List<ClassSlot> slots) {
  final result = List<SlotLane>.filled(slots.length, const SlotLane(0, 1));

  var i = 0;
  while (i < slots.length) {
    // Find the group [i, j) of slots that overlap in a chain.
    var groupEnd = slots[i].end;
    var j = i + 1;
    while (j < slots.length && slots[j].start.isBefore(groupEnd)) {
      if (slots[j].end.isAfter(groupEnd)) groupEnd = slots[j].end;
      j++;
    }

    final laneEnds = <DateTime>[];
    final lanes = <int>[];
    for (var k = i; k < j; k++) {
      var lane = laneEnds.indexWhere((end) => !end.isAfter(slots[k].start));
      if (lane == -1) {
        laneEnds.add(slots[k].end);
        lane = laneEnds.length - 1;
      } else {
        laneEnds[lane] = slots[k].end;
      }
      lanes.add(lane);
    }
    for (var k = i; k < j; k++) {
      result[k] = SlotLane(lanes[k - i], laneEnds.length);
    }
    i = j;
  }
  return result;
}
