import '../../data/models/assessment.dart';
import '../../data/models/course_content.dart';
import 'assignment_status.dart';
import 'time_format.dart';

String _marks(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

/// "Overdue by 2 days", "Due today, 23:59", "Due tomorrow, 18:00", ...
/// Same wording as the personal assignments use.
String dueLabelFor(DateTime dueAt, DateTime now, {required bool done}) {
  final time = formatTime(dueAt);
  if (done) return 'Due ${formatShortDate(dueAt)}, $time';

  if (dueAt.isBefore(now)) {
    final diff = now.difference(dueAt);
    if (diff.inMinutes < 60) {
      final minutes = diff.inMinutes < 1 ? 1 : diff.inMinutes;
      return 'Overdue by $minutes min';
    }
    if (diff.inHours < 24) return 'Overdue by ${diff.inHours}h';
    final days = diff.inDays;
    return 'Overdue by $days ${days == 1 ? 'day' : 'days'}';
  }

  final days = calendarDaysBetween(now, dueAt);
  if (days == 0) return 'Due today, $time';
  if (days == 1) return 'Due tomorrow, $time';
  if (days < 7) return 'Due in $days days · $time';
  return 'Due ${formatShortDate(dueAt)}, $time';
}

/// An official assignment (given by a teacher) together with this
/// student's own hand-in for it.
class OfficialTask {
  const OfficialTask({
    required this.courseId,
    required this.courseCode,
    required this.courseName,
    required this.colorValue,
    required this.assignment,
    this.submission,
  });

  final String courseId;
  final String courseCode;
  final String courseName;
  final int colorValue;
  final CourseAssignment assignment;
  final Submission? submission;

  String get id => '$courseId/${assignment.id}';

  /// The page where the student hands in the work and sees marks.
  String get route =>
      '/student/more/university/$courseId/assignment/${assignment.id}';

  bool get isSubmitted => submission?.hasFile ?? false;
  bool get isGraded => submission?.isGraded ?? false;

  /// Handed in, or marked by the teacher. The student cannot tick it off.
  bool get isDone => isSubmitted || isGraded;

  bool get isLate => submission?.isLateFor(assignment.dueAt) ?? false;

  /// "8/10", "7.5/10", or "8" when the assignment has no total marks.
  String? get gradeLabel {
    final marks = submission?.marks;
    if (marks == null) return null;
    final max = assignment.maxMarks;
    return max == null ? _marks(marks) : '${_marks(marks)}/${_marks(max)}';
  }

  AssignmentStatus statusAt(DateTime now) {
    if (isDone) return AssignmentStatus.completed;
    return assignment.dueAt.isBefore(now)
        ? AssignmentStatus.overdue
        : AssignmentStatus.pending;
  }

  /// Still open and due within the next 24 hours.
  bool isDueSoon(DateTime now) =>
      !isDone &&
      assignment.dueAt.isAfter(now) &&
      assignment.dueAt.difference(now) <= const Duration(hours: 24);

  String dueLabel(DateTime now) =>
      dueLabelFor(assignment.dueAt, now, done: isDone);
}
