import '../../data/models/grading_weights.dart';

enum TotalPart { assignments, quizzes, midterm, finalExam, attendance }

String totalPartLabel(TotalPart p) => switch (p) {
  TotalPart.assignments => 'Assignments',
  TotalPart.quizzes => 'Quizzes',
  TotalPart.midterm => 'Midterm paper',
  TotalPart.finalExam => 'Final paper',
  TotalPart.attendance => 'Attendance',
};

double weightOf(GradingWeights w, TotalPart p) => switch (p) {
  TotalPart.assignments => w.assignments,
  TotalPart.quizzes => w.quizzes,
  TotalPart.midterm => w.midterm,
  TotalPart.finalExam => w.finalExam,
  TotalPart.attendance => w.attendance,
};

String _fmt(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

/// One piece of work in a part of the course total, e.g. "Quiz 1: 8 / 10".
class ItemLine {
  const ItemLine({
    required this.label,
    this.marks,
    this.maxMarks,
    this.absent = false,
  });

  final String label;
  final double? marks;
  final double? maxMarks;

  /// The student was absent, so the marks are 0.
  final bool absent;

  /// Counted in the total: it has marks and a total to compare them with.
  bool get counts => marks != null && maxMarks != null && maxMarks! > 0;

  String get text {
    final max = maxMarks;
    if (absent) return 'Absent · 0${max != null ? ' / ${_fmt(max)}' : ''}';
    final m = marks;
    if (m == null) return 'Not marked yet';
    if (max == null || max <= 0) return '${_fmt(m)} (no total marks set)';
    return '${_fmt(m)} / ${_fmt(max)}';
  }
}

/// All the items of one part (every assignment, every quiz of a type...).
class PartInput {
  const PartInput({this.items = const []});

  final List<ItemLine> items;
}

class PartScore {
  const PartScore({
    required this.part,
    required this.weight,
    this.percent,
    this.items = const [],
  });

  final TotalPart part;
  final double weight;

  /// 0 to 100, or null if nothing in this part is marked yet.
  final double? percent;
  final List<ItemLine> items;

  int get counted => items.where((i) => i.counts).length;
  int get available => items.length;

  /// Points earned out of [weight].
  double? get points => percent == null ? null : weight * percent! / 100;
}

class CourseTotal {
  const CourseTotal(this.parts);

  final List<PartScore> parts;

  double get totalWeight => parts.fold(0.0, (s, p) => s + p.weight);

  /// The weight of the parts that already have a score.
  double get coveredWeight => parts
      .where((p) => p.weight > 0 && p.percent != null)
      .fold(0.0, (s, p) => s + p.weight);

  /// Points earned so far, out of [coveredWeight].
  double get pointsSoFar => parts
      .where((p) => p.weight > 0 && p.percent != null)
      .fold(0.0, (s, p) => s + p.points!);

  /// True when every part that counts has at least one score.
  bool get isComplete => totalWeight > 0 && coveredWeight >= totalWeight;

  /// The parts that count towards the total but have no score yet.
  List<PartScore> get notMarked =>
      parts.where((p) => p.weight > 0 && p.percent == null).toList();

  /// The total so far, 0 to 100, over the parts that have a score.
  /// Null if nothing is marked yet.
  double? get percent {
    final covered = coveredWeight;
    return covered == 0 ? null : pointsSoFar / covered * 100;
  }
}

/// Total marks gained divided by total marks possible, as a percentage.
/// Only items that have marks and a total are used.
double? percentOfItems(List<ItemLine> items) {
  var max = 0.0;
  var got = 0.0;
  for (final i in items) {
    if (!i.counts) continue;
    max += i.maxMarks!;
    got += i.marks!;
  }
  return max <= 0 ? null : (got / max * 100).clamp(0, 100).toDouble();
}

CourseTotal computeCourseTotal({
  required GradingWeights weights,
  required Map<TotalPart, PartInput> inputs,
  required double? attendancePercent,
}) {
  final parts = <PartScore>[];
  for (final p in TotalPart.values) {
    final w = weightOf(weights, p);
    if (p == TotalPart.attendance) {
      parts.add(PartScore(part: p, weight: w, percent: attendancePercent));
      continue;
    }
    final items = (inputs[p] ?? const PartInput()).items;
    parts.add(
      PartScore(
        part: p,
        weight: w,
        percent: percentOfItems(items),
        items: items,
      ),
    );
  }
  return CourseTotal(parts);
}
