import 'package:campusmate/core/utils/official_reminder_plan.dart';
import 'package:campusmate/core/utils/official_task.dart';
import 'package:campusmate/data/models/assessment.dart';
import 'package:campusmate/data/models/course_content.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Monday 2 Nov 2026, 09:30
  final now = DateTime(2026, 11, 2, 9, 30);

  OfficialTask task(String id, DateTime due, {bool handedIn = false}) {
    return OfficialTask(
      courseId: 'c1',
      courseCode: 'cs201',
      courseName: 'Data Structures',
      colorValue: 0xFF2F5BD3,
      assignment: CourseAssignment(
        id: id,
        courseId: 'c1',
        title: 'Lab $id',
        description: '',
        dueAt: due,
      ),
      submission: handedIn
          ? Submission(
              studentUid: 'u1',
              link: 'https://drive.google.com/file/d/abc',
              submittedAt: DateTime(2026, 11, 1),
            )
          : null,
    );
  }

  test(
    'a task due in 3 days gets a reminder a day before and 2 hours before',
    () {
      final due = now.add(const Duration(days: 3));
      final plans = planOfficialReminders([task('a1', due)], now);
      expect(plans.length, 2);
      expect(plans[0].when, due.subtract(const Duration(hours: 24)));
      expect(plans[1].when, due.subtract(const Duration(hours: 2)));
      expect(plans[0].title, 'Lab a1');
      expect(plans[0].body, contains('CS201'));
    },
  );

  test('a reminder that is already in the past is left out', () {
    final due = now.add(const Duration(hours: 10));
    final plans = planOfficialReminders([task('a1', due)], now);
    expect(plans.length, 1);
    expect(plans.single.when, due.subtract(const Duration(hours: 2)));
  });

  test('handed in, overdue and far away tasks get nothing', () {
    final plans = planOfficialReminders([
      task('done', now.add(const Duration(days: 2)), handedIn: true),
      task('late', now.subtract(const Duration(hours: 1))),
      task('far', now.add(const Duration(days: 30))),
    ], now);
    expect(plans, isEmpty);
  });

  test('ids are stable and different for every reminder', () {
    final due = now.add(const Duration(days: 3));
    final a = planOfficialReminders([task('a1', due), task('a2', due)], now);
    final b = planOfficialReminders([task('a1', due), task('a2', due)], now);
    expect({for (final p in a) p.id}.length, 4);
    expect(a.map((p) => p.id).toSet(), b.map((p) => p.id).toSet());
  });

  test('only the soonest reminders are kept', () {
    final tasks = [
      for (var i = 0; i < 40; i++)
        task('t$i', now.add(Duration(days: 2, hours: i))),
    ];
    final plans = planOfficialReminders(tasks, now, maxCount: 30);
    expect(plans.length, 30);
    final times = plans.map((p) => p.when).toList();
    expect(times, [...times]..sort());
  });
}
