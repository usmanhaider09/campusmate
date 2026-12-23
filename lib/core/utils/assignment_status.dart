import '../../data/models/assignment.dart';
import 'time_format.dart';

enum AssignmentStatus { pending, overdue, completed }

/// A completed assignment is never "pending" or "overdue", even if its
/// due date has passed.
AssignmentStatus statusOf(Assignment a, DateTime now) {
  if (a.isCompleted) return AssignmentStatus.completed;
  return a.dueAt.isBefore(now)
      ? AssignmentStatus.overdue
      : AssignmentStatus.pending;
}

/// Still open and due within the next 24 hours.
bool isDueSoon(Assignment a, DateTime now) =>
    !a.isCompleted &&
    a.dueAt.isAfter(now) &&
    a.dueAt.difference(now) <= const Duration(hours: 24);

/// "Overdue by 2 days", "Due today, 23:59", "Due tomorrow, 18:00", ...
String dueLabel(Assignment a, DateTime now) {
  final time = formatTime(a.dueAt);
  if (a.isCompleted) return 'Due ${formatShortDate(a.dueAt)}, $time';

  if (a.dueAt.isBefore(now)) {
    final diff = now.difference(a.dueAt);
    if (diff.inMinutes < 60) {
      final minutes = diff.inMinutes < 1 ? 1 : diff.inMinutes;
      return 'Overdue by $minutes min';
    }
    if (diff.inHours < 24) return 'Overdue by ${diff.inHours}h';
    final days = diff.inDays;
    return 'Overdue by $days ${days == 1 ? 'day' : 'days'}';
  }

  final days = calendarDaysBetween(now, a.dueAt);
  if (days == 0) return 'Due today, $time';
  if (days == 1) return 'Due tomorrow, $time';
  if (days < 7) return 'Due in $days days · $time';
  return 'Due ${formatShortDate(a.dueAt)}, $time';
}

String? reminderOffsetLabel(Duration offset) {
  if (offset == const Duration(hours: 1)) return '1 hour before';
  if (offset == const Duration(days: 1)) return '1 day before';
  if (offset == const Duration(days: 3)) return '3 days before';
  return null;
}

/// "1 day before · Tue, 20 Oct, 23:59" or "No reminder".
String reminderSummary(Assignment a) {
  final r = a.reminderAt;
  if (r == null) return 'No reminder';
  final offset = reminderOffsetLabel(a.dueAt.difference(r));
  final when = '${formatShortDate(r)}, ${formatTime(r)}';
  return offset == null ? when : '$offset · $when';
}
