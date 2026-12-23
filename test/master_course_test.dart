import 'package:flutter_test/flutter_test.dart';

import 'package:campusmate/data/models/master_course.dart';

MasterCourse course({
  String code = ' cs304 ',
  List<int> days = const [],
  String? start,
  String? end,
  String room = '',
}) {
  return MasterCourse(
    id: 'c1',
    universityId: 'uet',
    name: 'Design and Analysis of Algorithms',
    code: code,
    creditHours: 3,
    semester: 'Fall 2026',
    days: days,
    startTime: start,
    endTime: end,
    room: room,
  );
}

void main() {
  group('MasterCourse', () {
    test('codeKey is trimmed and upper case', () {
      expect(course().codeKey, 'CS304');
    });

    test('hasSchedule needs days and both times', () {
      expect(course().hasSchedule, isFalse);
      expect(course(days: [1], start: '09:00').hasSchedule, isFalse);
      expect(course(days: [], start: '09:00', end: '10:15').hasSchedule, isFalse);
      expect(
        course(days: [1], start: '09:00', end: '10:15').hasSchedule,
        isTrue,
      );
    });

    test('scheduleLabel lists the days in week order', () {
      final c = course(days: [3, 1], start: '09:00', end: '10:15');
      expect(c.scheduleLabel, 'Mon Wed · 09:00-10:15');
    });

    test('scheduleLabel without a schedule', () {
      expect(course().scheduleLabel, 'No class times yet');
    });

    test('fromMap reads every field', () {
      final c = MasterCourse.fromMap('abc', {
        'universityId': 'uet',
        'name': 'Databases',
        'code': 'CS301',
        'creditHours': 4,
        'semester': 'Spring 2027',
        'department': 'Computer Science',
        'teacherId': 't1',
        'teacherName': 'Alia Mavid',
        'days': [2, 4],
        'startTime': '11:00',
        'endTime': '12:15',
        'room': 'B 204',
        'isActive': false,
      });
      expect(c.id, 'abc');
      expect(c.creditHours, 4);
      expect(c.teacherId, 't1');
      expect(c.teacherName, 'Alia Mavid');
      expect(c.days, [2, 4]);
      expect(c.room, 'B 204');
      expect(c.isActive, isFalse);
    });

    test('fromMap accepts numbers stored as doubles', () {
      final c = MasterCourse.fromMap('abc', {
        'creditHours': 3.0,
        'days': [1.0, 3.0],
      });
      expect(c.creditHours, 3);
      expect(c.days, [1, 3]);
    });

    test('fromMap falls back to safe defaults', () {
      final c = MasterCourse.fromMap('abc', {});
      expect(c.name, '');
      expect(c.creditHours, 3);
      expect(c.teacherId, isNull);
      expect(c.days, isEmpty);
      expect(c.isActive, isTrue);
    });
  });
}