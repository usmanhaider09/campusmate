import '../../data/models/grade_record.dart';
import 'grading_scales.dart';
import 'semester_utils.dart';

/// The result of a GPA calculation over a set of courses.
///
///   GPA = sum(grade points x credit hours) / sum(credit hours)
///
/// Only courses that are included AND have a usable grade are counted.
/// A missing grade is never treated as zero.
class GpaResult {
  const GpaResult({
    required this.credits,
    required this.qualityPoints,
    required this.counted,
    required this.ungraded,
    required this.excluded,
  });

  /// Total credit hours of the counted courses.
  final int credits;

  /// Sum of (grade points x credit hours).
  final double qualityPoints;
  final List<GradeRecord> counted;

  /// Included courses that have no usable grade yet.
  final List<GradeRecord> ungraded;

  /// Courses the student turned off ("Count in GPA").
  final List<GradeRecord> excluded;

  bool get hasGpa => credits > 0;

  /// Null when no credits are counted (never divides by zero).
  double? get gpa => credits > 0 ? qualityPoints / credits : null;
}

GpaResult calculateGpa(Iterable<GradeRecord> records, GradingScale scale) {
  var credits = 0;
  var quality = 0.0;
  final counted = <GradeRecord>[];
  final ungraded = <GradeRecord>[];
  final excluded = <GradeRecord>[];

  for (final r in records) {
    if (!r.included) {
      excluded.add(r);
      continue;
    }
    final points = r.pointsIn(scale);
    if (points == null || r.creditHours <= 0) {
      ungraded.add(r);
      continue;
    }
    credits += r.creditHours;
    quality += points * r.creditHours;
    counted.add(r);
  }

  return GpaResult(
    credits: credits,
    qualityPoints: quality,
    counted: counted,
    ungraded: ungraded,
    excluded: excluded,
  );
}

class SemesterGpa {
  const SemesterGpa(this.semester, this.result);

  final String semester;
  final GpaResult result;
}

/// One entry per semester that has records, oldest first.
List<SemesterGpa> semesterBreakdown(
  Iterable<GradeRecord> records,
  GradingScale scale,
) {
  final groups = <String, List<GradeRecord>>{};
  for (final r in records) {
    groups.putIfAbsent(r.semester, () => []).add(r);
  }
  final semesters = groups.keys.toList()
    ..sort((a, b) {
      final byTime = SemesterUtils.sortKey(a)
          .compareTo(SemesterUtils.sortKey(b));
      return byTime != 0 ? byTime : a.compareTo(b);
    });
  return [
    for (final s in semesters) SemesterGpa(s, calculateGpa(groups[s]!, scale)),
  ];
}
