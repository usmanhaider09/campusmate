import 'package:campusmate/core/utils/timetable_conflicts.dart';
import 'package:campusmate/data/models/course.dart';
import 'package:flutter_test/flutter_test.dart';

Course course(
  String id,
  List<int> days,
  String start,
  String end, {
  String semester = 'Fall 2026',
}) {
  return Course(
    id: id,
    name: id,
    code: id,
    creditHours: 3,
    colorValue: 0xFF000000,
    semester: semester,
    days: days,
    startTime: start,
    endTime: end,
  );
}

void main() {
  test('detects overlapping classes on the same day', () {
    final a = course('A', [1, 3], '10:00', '11:15');
    final b = course('B', [1], '11:00', '12:00');
    expect(findScheduleConflicts(a, [b]).map((c) => c.id), ['B']);
  });

  test('back-to-back classes do not conflict', () {
    final a = course('A', [1], '10:00', '11:15');
    final b = course('B', [1], '11:15', '12:30');
    expect(findScheduleConflicts(a, [b]), isEmpty);
  });

  test('different days or semesters do not conflict', () {
    final a = course('A', [1], '10:00', '11:15');
    final otherDay = course('B', [2], '10:00', '11:15');
    final otherSemester = course(
      'C',
      [1],
      '10:00',
      '11:15',
      semester: 'Spring 2026',
    );
    expect(findScheduleConflicts(a, [otherDay, otherSemester]), isEmpty);
  });
}
