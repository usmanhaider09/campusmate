import 'package:campusmate/core/utils/assignment_status.dart';
import 'package:campusmate/core/utils/notification_builder.dart';
import 'package:campusmate/core/utils/official_task.dart';
import 'package:campusmate/data/models/app_notification.dart';
import 'package:campusmate/data/models/assessment.dart';
import 'package:campusmate/data/models/course_content.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Monday 2 Nov 2026, 09:30
  final now = DateTime(2026, 11, 2, 9, 30);

  OfficialTask task({
    required DateTime due,
    Submission? submission,
    double? maxMarks,
  }) {
    return OfficialTask(
      courseId: 'c1',
      courseCode: 'cs201',
      courseName: 'Data Structures',
      colorValue: 0xFF2F5BD3,
      assignment: CourseAssignment(
        id: 'a1',
        courseId: 'c1',
        title: 'Lab 1',
        description: '',
        dueAt: due,
        maxMarks: maxMarks,
      ),
      submission: submission,
    );
  }

  Submission handedIn({DateTime? at, double? marks}) => Submission(
    studentUid: 'u1',
    link: 'https://drive.google.com/file/d/abc',
    submittedAt: at ?? DateTime(2026, 11, 1),
    marks: marks,
  );

  group('status', () {
    test('not handed in and due later is pending', () {
      final t = task(due: now.add(const Duration(days: 1)));
      expect(t.statusAt(now), AssignmentStatus.pending);
      expect(t.isDone, isFalse);
      expect(t.dueLabel(now), 'Due tomorrow, 09:30');
    });

    test('not handed in and past the due time is overdue', () {
      final t = task(due: now.subtract(const Duration(days: 1)));
      expect(t.statusAt(now), AssignmentStatus.overdue);
      expect(t.dueLabel(now), 'Overdue by 1 day');
    });

    test('handing in makes it done, even after the due time', () {
      final t = task(
        due: now.subtract(const Duration(days: 1)),
        submission: handedIn(),
      );
      expect(t.isDone, isTrue);
      expect(t.statusAt(now), AssignmentStatus.completed);
    });

    test('a hand-in after the due time is late', () {
      final due = DateTime(2026, 11, 1);
      final late = task(
        due: due,
        submission: handedIn(at: DateTime(2026, 11, 2)),
      );
      final onTime = task(
        due: due,
        submission: handedIn(at: DateTime(2026, 10, 31)),
      );
      expect(late.isLate, isTrue);
      expect(onTime.isLate, isFalse);
    });

    test('marks given without a file also count as done', () {
      final t = task(
        due: now.subtract(const Duration(days: 2)),
        submission: const Submission(studentUid: 'u1', marks: 8),
        maxMarks: 10,
      );
      expect(t.isSubmitted, isFalse);
      expect(t.isGraded, isTrue);
      expect(t.isDone, isTrue);
      expect(t.gradeLabel, '8/10');
    });

    test('grade label without total marks, and with decimals', () {
      final plain = task(due: now, submission: handedIn(marks: 7));
      final decimal = task(
        due: now,
        submission: handedIn(marks: 7.5),
        maxMarks: 10,
      );
      expect(plain.gradeLabel, '7');
      expect(decimal.gradeLabel, '7.5/10');
    });
  });

  group('notifications', () {
    List<AppNotification> build(List<OfficialTask> tasks) => buildNotifications(
      now: now,
      semester: 'Fall 2026',
      assignments: const [],
      courses: const [],
      records: const [],
      threshold: 75,
      officialTasks: tasks,
    );

    test('an overdue official assignment is announced', () {
      final items = build([task(due: now.subtract(const Duration(hours: 5)))]);
      expect(items.single.kind, NotificationKind.assignmentOverdue);
      expect(items.single.title, 'Lab 1');
      expect(items.single.route, '/student/more/university/c1/assignment/a1');
    });

    test('one due within 48 hours is announced, a far one is not', () {
      final soon = build([task(due: now.add(const Duration(hours: 20)))]);
      final far = build([task(due: now.add(const Duration(days: 5)))]);
      expect(soon.single.kind, NotificationKind.assignmentDue);
      expect(far, isEmpty);
    });

    test('a handed-in assignment gives no alert', () {
      final items = build([
        task(
          due: now.subtract(const Duration(days: 1)),
          submission: handedIn(),
        ),
      ]);
      expect(items, isEmpty);
    });

    test('changing the due date gives a new alert id', () {
      final a = build([task(due: now.add(const Duration(hours: 5)))]);
      final b = build([task(due: now.add(const Duration(hours: 6)))]);
      expect(a.single.id, isNot(b.single.id));
    });
  });
}
