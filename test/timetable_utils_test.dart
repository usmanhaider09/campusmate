import 'package:campusmate/core/utils/next_class.dart';
import 'package:campusmate/core/utils/timetable_utils.dart';
import 'package:campusmate/data/models/course.dart';
import 'package:flutter_test/flutter_test.dart';

Course course(String id, List<int> days, String start, String end) {
  return Course(
    id: id,
    name: id,
    code: id,
    creditHours: 3,
    colorValue: 0xFF000000,
    semester: 'Fall 2026',
    days: days,
    startTime: start,
    endTime: end,
  );
}

void main() {
  // Monday, 2 November 2026.
  final monday = DateTime(2026, 11, 2);

  final a = course('A', [1, 3], '10:00', '11:15');
  final b = course('B', [1], '11:00', '12:00');
  final c = course('C', [1], '12:00', '13:00');
  final d = course('D', [2], '10:00', '11:15');

  group('conflicts', () {
    test('finds overlaps on a shared day, ignoring back-to-back classes', () {
      final conflicts = findAllConflicts([a, b, c, d]);
      expect(conflicts, hasLength(1));
      expect(conflicts.first.weekday, 1);
      expect({conflicts.first.a.id, conflicts.first.b.id}, {'A', 'B'});
    });

    test('classes on different days never conflict', () {
      expect(findAllConflicts([a, d]), isEmpty);
    });

    test('courses without a schedule are ignored', () {
      final none = Course(
        id: 'X',
        name: 'X',
        code: 'X',
        creditHours: 3,
        colorValue: 0xFF000000,
        semester: 'Fall 2026',
      );
      expect(findAllConflicts([a, none]), isEmpty);
    });
  });

  group('day layout', () {
    test('flags the overlapping classes of a day', () {
      final slots = classesOn([a, b, c], monday);
      expect(slots.map((s) => s.course.id), ['A', 'B', 'C']);
      expect(overlapFlags(slots), [true, true, false]);
      expect(overlapNames(slots, 0), 'B');
      expect(overlapNames(slots, 2), '');
    });

    test('overlapping classes get side-by-side lanes', () {
      final slots = classesOn([a, b, c], monday);
      final lanes = layoutLanes(slots);
      expect(lanes[0].lane, 0);
      expect(lanes[0].laneCount, 2);
      expect(lanes[1].lane, 1);
      expect(lanes[1].laneCount, 2);
      expect(lanes[2].lane, 0);
      expect(lanes[2].laneCount, 1);
    });
  });

  group('dates', () {
    test('mondayOf returns the Monday of any day that week', () {
      expect(mondayOf(DateTime(2026, 11, 2)), DateTime(2026, 11, 2));
      expect(mondayOf(DateTime(2026, 11, 4)), DateTime(2026, 11, 2));
      expect(mondayOf(DateTime(2026, 11, 8)), DateTime(2026, 11, 2));
    });

    test('addDays works across a month end', () {
      expect(addDays(DateTime(2026, 10, 31), 1), DateTime(2026, 11, 1));
      expect(addDays(DateTime(2026, 11, 1), -1), DateTime(2026, 10, 31));
    });

    test('durations read naturally', () {
      expect(formatDuration(45), '45 min');
      expect(formatDuration(75), '1h 15m');
      expect(formatDuration(120), '2h');
    });
  });
}
