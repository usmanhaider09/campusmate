import '../../data/models/course.dart';

/// Courses (in the same semester) whose class times overlap [candidate]'s.
/// Back-to-back classes (one ends exactly when the next starts) are fine.
List<Course> findScheduleConflicts(Course candidate, Iterable<Course> others) {
  final start = candidate.startMinutes;
  final end = candidate.endMinutes;
  if (start == null || end == null || candidate.days.isEmpty) return const [];

  final conflicts = <Course>[];
  for (final other in others) {
    if (other.id == candidate.id) continue;
    if (other.semester != candidate.semester) continue;
    final otherStart = other.startMinutes;
    final otherEnd = other.endMinutes;
    if (otherStart == null || otherEnd == null) continue;

    final sharesDay = other.days.any(candidate.days.contains);
    if (sharesDay && start < otherEnd && otherStart < end) {
      conflicts.add(other);
    }
  }
  return conflicts;
}
