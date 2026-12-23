import 'package:campusmate/core/utils/assignment_status.dart';
import 'package:campusmate/data/models/assignment.dart';
import 'package:flutter_test/flutter_test.dart';

Assignment make({
  required DateTime due,
  bool done = false,
  DateTime? reminder,
}) {
  return Assignment(
    id: 'a',
    courseId: 'c',
    title: 'Report',
    dueAt: due,
    notificationId: 1,
    isCompleted: done,
    reminderAt: reminder,
  );
}

void main() {
  final now = DateTime(2026, 11, 2, 12, 0);

  test('open assignment before its deadline is pending', () {
    final a = make(due: DateTime(2026, 11, 5, 23, 59));
    expect(statusOf(a, now), AssignmentStatus.pending);
  });

  test('open assignment after its deadline is overdue', () {
    final a = make(due: DateTime(2026, 11, 1, 23, 59));
    expect(statusOf(a, now), AssignmentStatus.overdue);
  });

  test('a completed assignment is never pending or overdue', () {
    final a = make(due: DateTime(2026, 11, 1, 23, 59), done: true);
    expect(statusOf(a, now), AssignmentStatus.completed);
  });

  test('due labels read naturally', () {
    expect(
      dueLabel(make(due: DateTime(2026, 11, 2, 23, 59)), now),
      'Due today, 23:59',
    );
    expect(
      dueLabel(make(due: DateTime(2026, 11, 3, 18, 0)), now),
      'Due tomorrow, 18:00',
    );
    expect(
      dueLabel(make(due: DateTime(2026, 10, 31, 12, 0)), now),
      'Overdue by 2 days',
    );
    expect(
      dueLabel(make(due: DateTime(2026, 11, 2, 11, 0)), now),
      'Overdue by 1h',
    );
  });

  test('due soon means open and within 24 hours', () {
    expect(isDueSoon(make(due: DateTime(2026, 11, 3, 9, 0)), now), isTrue);
    expect(isDueSoon(make(due: DateTime(2026, 11, 5, 9, 0)), now), isFalse);
    expect(
      isDueSoon(make(due: DateTime(2026, 11, 3, 9, 0), done: true), now),
      isFalse,
    );
  });

  test('reminder summary names common offsets', () {
    final due = DateTime(2026, 11, 5, 23, 59);
    final a = make(due: due, reminder: due.subtract(const Duration(days: 1)));
    expect(reminderSummary(a), startsWith('1 day before'));
    expect(reminderSummary(make(due: due)), 'No reminder');
  });
}
