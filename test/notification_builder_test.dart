import 'package:campusmate/core/utils/notification_builder.dart';
import 'package:campusmate/data/models/app_notification.dart';
import 'package:campusmate/data/models/assignment.dart';
import 'package:campusmate/data/models/attendance_record.dart';
import 'package:campusmate/data/models/course.dart';
import 'package:flutter_test/flutter_test.dart';

// Monday, 2 November 2026, 09:30.
final now = DateTime(2026, 11, 2, 9, 30);

final course = Course(
  id: 'c1',
  name: 'Data Structures',
  code: 'cs201',
  creditHours: 3,
  colorValue: 0xFF000000,
  semester: 'Fall 2026',
  days: const [1],
  startTime: '10:00',
  endTime: '11:15',
  room: 'B 204',
);

Assignment assignment(String id, DateTime due, {bool done = false}) {
  return Assignment(
    id: id,
    courseId: 'c1',
    title: 'Task $id',
    dueAt: due,
    notificationId: 1,
    isCompleted: done,
  );
}

List<AttendanceRecord> records(int attended, int missed) {
  return [
    for (var i = 0; i < attended; i++)
      AttendanceRecord(
        id: 'a$i',
        courseId: 'c1',
        date: DateTime(2026, 9, 1 + i),
        status: AttendanceStatus.attended,
      ),
    for (var i = 0; i < missed; i++)
      AttendanceRecord(
        id: 'm$i',
        courseId: 'c1',
        date: DateTime(2026, 10, 1 + i),
        status: AttendanceStatus.missed,
      ),
  ];
}

List<AppNotification> build({
  List<Assignment> assignments = const [],
  List<AttendanceRecord> attendance = const [],
  String semester = 'Fall 2026',
  NotificationPrefs prefs = const NotificationPrefs(),
}) {
  return buildNotifications(
    now: now,
    semester: semester,
    assignments: assignments,
    courses: [course],
    records: attendance,
    threshold: 75,
    prefs: prefs,
  );
}

void main() {
  group('assignments', () {
    // These tests are about assignments only, so class alerts are off.
    const noClasses = NotificationPrefs(classes: false);

    test('overdue and due-soon appear; completed and far-off do not', () {
      final items = build(
        prefs: noClasses,
        assignments: [
          assignment('1', now.subtract(const Duration(days: 1))),
          assignment('2', now.add(const Duration(hours: 5))),
          assignment('3', now.add(const Duration(days: 5))),
          assignment('4', now.subtract(const Duration(days: 1)), done: true),
        ],
      );

      expect(items.map((n) => n.kind), [
        NotificationKind.assignmentOverdue,
        NotificationKind.assignmentDue,
      ]);

      expect(items.first.title, 'Task 1');
      expect(items.first.route, '/student/assignments/1');
    });

    test('changing the due date gives a new alert id', () {
      final a = build(
        prefs: noClasses,
        assignments: [assignment('1', now.add(const Duration(hours: 5)))],
      );

      final b = build(
        prefs: noClasses,
        assignments: [assignment('1', now.add(const Duration(hours: 6)))],
      );

      expect(a.first.id, isNot(b.first.id));
    });
  });

  group('classes', () {
    test('a class starting within the hour is announced', () {
      final items = build();
      expect(items, hasLength(1));
      expect(items.first.kind, NotificationKind.classSoon);
      expect(items.first.title, 'Data Structures starts in 30 min');
    });

    test('courses of another semester are ignored', () {
      expect(build(semester: 'Spring 2026'), isEmpty);
    });
  });

  group('attendance', () {
    test('below the minimum is urgent', () {
      final items = build(attendance: records(14, 6));
      final critical = items.where(
        (n) => n.kind == NotificationKind.attendanceCritical,
      );

      expect(critical, hasLength(1));
      expect(critical.first.title, 'CS201 is below 75%');
    });

    test('one safe miss left is a warning', () {
      final items = build(attendance: records(16, 4));

      expect(
        items.any((n) => n.kind == NotificationKind.attendanceWarning),
        isTrue,
      );
    });

    test('a healthy course has no attendance alert', () {
      final items = build(attendance: records(19, 1));

      expect(
        items.any((n) => n.category == NotificationCategory.attendance),
        isFalse,
      );
    });
  });

  group('order and preferences', () {
    test('urgent alerts come first', () {
      final items = build(
        assignments: [
          assignment('1', now.add(const Duration(hours: 5))),
          assignment('2', now.subtract(const Duration(days: 2))),
        ],
        attendance: records(14, 6),
      );

      final urgentCount = items.where((n) => n.isUrgent).length;

      expect(urgentCount, 2);
      expect(items.take(urgentCount).every((n) => n.isUrgent), isTrue);
      expect(items.skip(urgentCount).every((n) => !n.isUrgent), isTrue);
    });

    test('turning a category off hides it', () {
      final items = build(
        assignments: [assignment('1', now.subtract(const Duration(days: 1)))],
        prefs: const NotificationPrefs(assignments: false),
      );

      expect(
        items.any((n) => n.category == NotificationCategory.assignments),
        isFalse,
      );

      expect(
        build(
          assignments: [assignment('1', now.subtract(const Duration(days: 1)))],
          attendance: records(14, 6),
          prefs: const NotificationPrefs(
            assignments: false,
            classes: false,
            attendance: false,
          ),
        ),
        isEmpty,
      );
    });
  });
}
