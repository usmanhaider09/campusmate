import 'grading_scales.dart';

class _Band {
  const _Band(this.min, this.label);

  final double min;
  final String label;
}

// Default "percentage -> letter" tables. Universities differ, so these are
// sensible starting points, one per letter scale.
const _us = [
  _Band(93, 'A'),
  _Band(90, 'A-'),
  _Band(87, 'B+'),
  _Band(83, 'B'),
  _Band(80, 'B-'),
  _Band(77, 'C+'),
  _Band(73, 'C'),
  _Band(70, 'C-'),
  _Band(67, 'D+'),
  _Band(60, 'D'),
  _Band(0, 'F'),
];

const _usPlus = [
  _Band(97, 'A+'),
  _Band(93, 'A'),
  _Band(90, 'A-'),
  _Band(87, 'B+'),
  _Band(83, 'B'),
  _Band(80, 'B-'),
  _Band(77, 'C+'),
  _Band(73, 'C'),
  _Band(70, 'C-'),
  _Band(67, 'D+'),
  _Band(63, 'D'),
  _Band(60, 'D-'),
  _Band(0, 'F'),
];

const _plain = [
  _Band(90, 'A'),
  _Band(80, 'B'),
  _Band(70, 'C'),
  _Band(60, 'D'),
  _Band(0, 'F'),
];

const _fourFive = [
  _Band(95, 'A+'),
  _Band(90, 'A'),
  _Band(85, 'B+'),
  _Band(80, 'B'),
  _Band(75, 'C+'),
  _Band(70, 'C'),
  _Band(65, 'D+'),
  _Band(60, 'D'),
  _Band(0, 'F'),
];

const _five = [
  _Band(90, 'A'),
  _Band(80, 'B'),
  _Band(70, 'C'),
  _Band(60, 'D'),
  _Band(50, 'E'),
  _Band(0, 'F'),
];

const _ten = [
  _Band(90, 'O'),
  _Band(80, 'A+'),
  _Band(70, 'A'),
  _Band(60, 'B+'),
  _Band(55, 'B'),
  _Band(50, 'C'),
  _Band(40, 'P'),
  _Band(0, 'F'),
];

const Map<String, List<_Band>> _bandsByScale = {
  'us4': _us,
  'us4thirds': _us,
  'us4plain': _plain,
  'four3': _usPlus,
  'four5': _fourFive,
  'five0': _five,
  'ten': _ten,
  'twelve': _usPlus,
};

/// A grade worked out for one grading scale: a letter on a letter scale,
/// otherwise a number (percentage, marks out of 20, custom maximum).
class ConvertedGrade {
  const ConvertedGrade({this.label, this.points});

  final String? label;
  final double? points;
}

/// Marks as a percentage (0 to 100), rounded to 2 decimals.
double percentOf(double marks, double outOf) {
  if (outOf <= 0) return 0;
  final p = (marks / outOf * 100).clamp(0, 100).toDouble();
  return double.parse(p.toStringAsFixed(2));
}

/// Turns marks into a grade on [scale]. Null if it cannot be worked out.
ConvertedGrade? gradeFromMarks({
  required double marks,
  required double outOf,
  required GradingScale scale,
}) {
  if (outOf <= 0 || marks < 0) return null;
  final percent = percentOf(marks, outOf);

  if (scale.hasLetters) {
    final table = _bandsByScale[scale.id];
    if (table == null) return null;
    for (final band in table) {
      if (percent >= band.min) return ConvertedGrade(label: band.label);
    }
    return null;
  }

  final points = scale.id == GradingScales.percentage.id
      ? percent
      : percent / 100 * scale.maxPoints;
  return ConvertedGrade(points: double.parse(points.toStringAsFixed(2)));
}

/// The grade a student gets on [scale].
///
/// 1. If the teacher typed a letter that exists on this scale, use it.
/// 2. Otherwise work it out from the marks.
ConvertedGrade? resolveGrade({
  required String teacherGrade,
  required double? marks,
  required double outOf,
  required GradingScale scale,
}) {
  final wanted = teacherGrade.trim().toUpperCase();
  if (scale.hasLetters && wanted.isNotEmpty) {
    for (final o in scale.options) {
      if (o.label.toUpperCase() == wanted) {
        return ConvertedGrade(label: o.label);
      }
    }
  }
  if (marks == null) return null;
  return gradeFromMarks(marks: marks, outOf: outOf, scale: scale);
}

/// "A- · 3.7 pts", "78.5%", "14.5 / 20"
String describeConverted(ConvertedGrade c, GradingScale scale) {
  final label = c.label;
  if (label != null) {
    final pts = scale.pointsFor(label);
    return pts == null ? label : '$label · ${formatPoints(pts)} pts';
  }
  final p = c.points;
  if (p == null) return '—';
  return scale.unit == '%'
      ? '${formatPoints(p)}%'
      : '${formatPoints(p)} / ${formatMax(scale.maxPoints)}';
}
