import '../../data/models/app_notification.dart';
import '../../data/models/assignment.dart';
import '../../data/models/attendance_record.dart';
import '../../data/models/course.dart';
import 'assignment_status.dart';
import 'attendance_calculator.dart';
import 'next_class.dart';
import 'official_task.dart';
import 'time_format.dart';

String _pct(double p) =>
    p == p.roundToDouble() ? '${p.round()}%' : '${p.toStringAsFixed(1)}%';

/// Works out the alerts for right now from the student's data.
/// Urgent ones come first.
List<AppNotification> buildNotifications({
  required DateTime now,
  required String semester,
  required List<Assignment> assignments,
  required List<Course> courses,
  required List<AttendanceRecord> records,
  required int threshold,
  List<OfficialTask> officialTasks = const [],
  NotificationPrefs prefs = const NotificationPrefs(),
}) {
  final out = <AppNotification>[];
  final courseById = {for (final c in courses) c.id: c};
  final inSemester = courses.where((c) => c.semester == semester).toList();

  // Assignments: overdue, or due within the next 48 hours.
  if (prefs.assignments) {
    for (final a in assignments) {
      if (a.isCompleted) continue;
      final code = courseById[a.courseId]?.code.toUpperCase() ?? 'Course';
      final stamp = a.dueAt.millisecondsSinceEpoch;
      final when = '${formatShortDate(a.dueAt)}, ${formatTime(a.dueAt)}';
      final route = '/student/assignments/${a.id}';

      if (a.dueAt.isBefore(now)) {
        out.add(
          AppNotification(
            id: 'overdue:${a.id}:$stamp',
            kind: NotificationKind.assignmentOverdue,
            title: a.title,
            message: '$code · ${dueLabel(a, now)}',
            whenLabel: when,
            at: a.dueAt,
            route: route,
          ),
        );
      } else if (a.dueAt.difference(now) <= const Duration(hours: 48)) {
        out.add(
          AppNotification(
            id: 'due:${a.id}:$stamp',
            kind: NotificationKind.assignmentDue,
            title: a.title,
            message: '$code · ${dueLabel(a, now)}',
            whenLabel: when,
            at: a.dueAt,
            route: route,
          ),
        );
      }
    }

    // A teacher's assignments the student has not handed in yet.
    for (final t in officialTasks) {
      if (t.isDone) continue;
      final due = t.assignment.dueAt;
      final stamp = due.millisecondsSinceEpoch;
      final when = '${formatShortDate(due)}, ${formatTime(due)}';
      final message = '${t.courseCode.toUpperCase()} · ${t.dueLabel(now)}';

      if (due.isBefore(now)) {
        out.add(
          AppNotification(
            id: 'overdue:official:${t.id}:$stamp',
            kind: NotificationKind.assignmentOverdue,
            title: t.assignment.title,
            message: message,
            whenLabel: when,
            at: due,
            route: t.route,
          ),
        );
      } else if (due.difference(now) <= const Duration(hours: 48)) {
        out.add(
          AppNotification(
            id: 'due:official:${t.id}:$stamp',
            kind: NotificationKind.assignmentDue,
            title: t.assignment.title,
            message: message,
            whenLabel: when,
            at: due,
            route: t.route,
          ),
        );
      }
    }
  }

  // Classes: happening now, or starting within the hour.
  if (prefs.classes) {
    for (final slot in classesOn(inSemester, now)) {
      final c = slot.course;
      final room = c.room.isEmpty ? '' : ' · ${c.room}';
      final id = 'class:${c.id}:${dateKeyOf(now)}';
      final route = '/student/courses/${c.id}';

      if (slot.isOngoing(now)) {
        out.add(
          AppNotification(
            id: id,
            kind: NotificationKind.classSoon,
            title: '${c.name} is on now',
            message: 'Ends at ${formatTime(slot.end)}$room',
            whenLabel: 'Today · ${formatTime(slot.start)}',
            at: slot.start,
            route: route,
          ),
        );
      } else if (slot.start.isAfter(now) &&
          slot.start.difference(now) <= const Duration(minutes: 60)) {
        final mins = slot.start.difference(now).inMinutes;
        out.add(
          AppNotification(
            id: id,
            kind: NotificationKind.classSoon,
            title: mins <= 0
                ? '${c.name} is starting now'
                : '${c.name} starts in $mins min',
            message: '${formatTime(slot.start)}$room',
            whenLabel: 'Today · ${formatTime(slot.start)}',
            at: slot.start,
            route: route,
          ),
        );
      }
    }
  }

  // Attendance: courses that are at risk or below the minimum.
  if (prefs.attendance) {
    for (final c in inSemester) {
      final summary = AttendanceSummary.fromRecords(
        records.where((r) => r.courseId == c.id),
        threshold,
      );
      final level = summary.level;
      if (level != AttendanceLevel.critical &&
          level != AttendanceLevel.warning) {
        continue;
      }
      final code = c.code.toUpperCase();
      final critical = level == AttendanceLevel.critical;
      out.add(
        AppNotification(
          id: 'attendance:${c.id}:${level.name}',
          kind: critical
              ? NotificationKind.attendanceCritical
              : NotificationKind.attendanceWarning,
          title: critical
              ? '$code is below $threshold%'
              : '$code attendance is at risk',
          message: '${_pct(summary.percentage ?? 0)} · ${summary.message}',
          whenLabel: 'Based on ${summary.eligible} classes',
          at: now,
          route: '/student/attendance/course/${c.id}',
        ),
      );
    }
  }

  out.sort((a, b) {
    final byUrgency = (b.isUrgent ? 1 : 0).compareTo(a.isUrgent ? 1 : 0);
    return byUrgency != 0 ? byUrgency : a.at.compareTo(b.at);
  });
  return out;
}
