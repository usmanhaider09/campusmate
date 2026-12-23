import 'package:campusmate/core/utils/next_class.dart';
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
  final a = course('A', [1], '10:00', '11:15');
  final b = course('B', [3], '09:00', '10:00');

  test('finds the upcoming class later the same day', () {
    final now = DateTime(2026, 11, 2, 9, 0);
    final slot = nextClass([a, b], now)!;
    expect(slot.course.id, 'A');
    expect(untilLabel(slot, now), 'in 1h');
  });

  test('a class in progress is "Happening now"', () {
    final now = DateTime(2026, 11, 2, 10, 30);
    final slot = nextClass([a, b], now)!;
    expect(slot.isOngoing(now), isTrue);
    expect(untilLabel(slot, now), 'Happening now');
  });

  test('after the last class, the next one is on a later day', () {
    final now = DateTime(2026, 11, 2, 12, 0);
    final slot = nextClass([a, b], now)!;
    expect(slot.course.id, 'B');
    expect(untilLabel(slot, now), 'Wednesday');
  });

  test('no scheduled classes gives null', () {
    final unscheduled = Course(
      id: 'X',
      name: 'X',
      code: 'X',
      creditHours: 3,
      colorValue: 0xFF000000,
      semester: 'Fall 2026',
    );
    expect(nextClass([unscheduled], DateTime(2026, 11, 2, 9)), isNull);
  });
}
