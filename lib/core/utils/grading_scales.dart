class GradeOption {
  const GradeOption(this.label, this.points);

  final String label;
  final double points;
}

class GradingScale {
  const GradingScale({
    required this.id,
    required this.name,
    required this.summary,
    required this.maxPoints,
    required this.options,
    this.unit = '',
    this.pointsLabel = 'Grade points',
    this.pointsHint = 'e.g. 3.5',
  });

  final String id;
  final String name;

  /// A short preview of the scale, shown when choosing one.
  final String summary;
  final double maxPoints;

  /// Letter grades. Empty for scales that are only a number (percentage,
  /// marks out of 20, a custom maximum): there the student types the number.
  final List<GradeOption> options;

  /// "%" for a percentage scale, otherwise empty.
  final String unit;

  /// Label and hint of the number field when a grade is typed in directly.
  final String pointsLabel;
  final String pointsHint;

  /// False for number-only scales (percentage, out of 20, custom).
  bool get hasLetters => options.isNotEmpty;

  /// Grade points for [label], or null if this scale has no such grade.
  double? pointsFor(String label) {
    for (final o in options) {
      if (o.label == label) return o.points;
    }
    return null;
  }

  bool hasGrade(String label) => pointsFor(label) != null;
}

/// Universities use different scales, so the student chooses one.
/// Always check your own university's grading table.
class GradingScales {
  GradingScales._();

  static const standard = GradingScale(
    id: 'us4',
    name: '4.0 scale · standard',
    summary: 'A 4.0 · A- 3.7 · B+ 3.3 · B 3.0 · B- 2.7 …',
    maxPoints: 4.0,
    options: [
      GradeOption('A', 4.0),
      GradeOption('A-', 3.7),
      GradeOption('B+', 3.3),
      GradeOption('B', 3.0),
      GradeOption('B-', 2.7),
      GradeOption('C+', 2.3),
      GradeOption('C', 2.0),
      GradeOption('C-', 1.7),
      GradeOption('D+', 1.3),
      GradeOption('D', 1.0),
      GradeOption('F', 0.0),
    ],
  );

  static const thirds = GradingScale(
    id: 'us4thirds',
    name: '4.0 scale · with thirds',
    summary: 'A 4.0 · A- 3.67 · B+ 3.33 · B 3.0 · B- 2.67 …',
    maxPoints: 4.0,
    options: [
      GradeOption('A', 4.0),
      GradeOption('A-', 3.67),
      GradeOption('B+', 3.33),
      GradeOption('B', 3.0),
      GradeOption('B-', 2.67),
      GradeOption('C+', 2.33),
      GradeOption('C', 2.0),
      GradeOption('C-', 1.67),
      GradeOption('D+', 1.33),
      GradeOption('D', 1.0),
      GradeOption('F', 0.0),
    ],
  );

  static const whole = GradingScale(
    id: 'us4plain',
    name: '4.0 scale · whole letters',
    summary: 'A 4 · B 3 · C 2 · D 1 · F 0',
    maxPoints: 4.0,
    options: [
      GradeOption('A', 4.0),
      GradeOption('B', 3.0),
      GradeOption('C', 2.0),
      GradeOption('D', 1.0),
      GradeOption('F', 0.0),
    ],
  );

  /// Used by some universities in Hong Kong, Canada and elsewhere,
  /// where an A+ is worth more than an A.
  static const fourThree = GradingScale(
    id: 'four3',
    name: '4.3 scale',
    summary: 'A+ 4.3 · A 4.0 · A- 3.7 · B+ 3.3 · B 3.0 …',
    maxPoints: 4.3,
    options: [
      GradeOption('A+', 4.3),
      GradeOption('A', 4.0),
      GradeOption('A-', 3.7),
      GradeOption('B+', 3.3),
      GradeOption('B', 3.0),
      GradeOption('B-', 2.7),
      GradeOption('C+', 2.3),
      GradeOption('C', 2.0),
      GradeOption('C-', 1.7),
      GradeOption('D+', 1.3),
      GradeOption('D', 1.0),
      GradeOption('D-', 0.7),
      GradeOption('F', 0.0),
    ],
  );

  /// Common in South Korea and Japan.
  static const fourFive = GradingScale(
    id: 'four5',
    name: '4.5 scale',
    summary: 'A+ 4.5 · A 4.0 · B+ 3.5 · B 3.0 · C+ 2.5 …',
    maxPoints: 4.5,
    options: [
      GradeOption('A+', 4.5),
      GradeOption('A', 4.0),
      GradeOption('B+', 3.5),
      GradeOption('B', 3.0),
      GradeOption('C+', 2.5),
      GradeOption('C', 2.0),
      GradeOption('D+', 1.5),
      GradeOption('D', 1.0),
      GradeOption('F', 0.0),
    ],
  );

  static const five = GradingScale(
    id: 'five0',
    name: '5.0 scale',
    summary: 'A 5 · B 4 · C 3 · D 2 · E 1 · F 0',
    maxPoints: 5.0,
    options: [
      GradeOption('A', 5.0),
      GradeOption('B', 4.0),
      GradeOption('C', 3.0),
      GradeOption('D', 2.0),
      GradeOption('E', 1.0),
      GradeOption('F', 0.0),
    ],
  );

  static const ten = GradingScale(
    id: 'ten',
    name: '10-point scale',
    summary: 'O 10 · A+ 9 · A 8 · B+ 7 · B 6 · C 5 · P 4 · F 0',
    maxPoints: 10.0,
    options: [
      GradeOption('O', 10.0),
      GradeOption('A+', 9.0),
      GradeOption('A', 8.0),
      GradeOption('B+', 7.0),
      GradeOption('B', 6.0),
      GradeOption('C', 5.0),
      GradeOption('P', 4.0),
      GradeOption('F', 0.0),
    ],
  );

  /// The 12-point scale (for example McMaster University in Canada).
  static const twelve = GradingScale(
    id: 'twelve',
    name: '12-point scale',
    summary: 'A+ 12 · A 11 · A- 10 · B+ 9 · B 8 · B- 7 …',
    maxPoints: 12.0,
    options: [
      GradeOption('A+', 12.0),
      GradeOption('A', 11.0),
      GradeOption('A-', 10.0),
      GradeOption('B+', 9.0),
      GradeOption('B', 8.0),
      GradeOption('B-', 7.0),
      GradeOption('C+', 6.0),
      GradeOption('C', 5.0),
      GradeOption('C-', 4.0),
      GradeOption('D+', 3.0),
      GradeOption('D', 2.0),
      GradeOption('D-', 1.0),
      GradeOption('F', 0.0),
    ],
  );

  /// Marks out of 20, used in France, Tunisia, Iran and other countries.
  /// There are no letters: the student types the mark.
  static const twenty = GradingScale(
    id: 'twenty',
    name: '20-point scale (marks out of 20)',
    summary: 'You type your mark out of 20, e.g. 14.5',
    maxPoints: 20.0,
    options: [],
    pointsLabel: 'Mark (out of 20)',
    pointsHint: 'e.g. 14.5',
  );

  /// For universities that give marks as a percentage instead of grades.
  /// The "GPA" is then the credit-weighted average percentage.
  static const percentage = GradingScale(
    id: 'percent',
    name: 'Percentage (0–100%)',
    summary: 'You type your marks as a percentage, e.g. 78.5',
    maxPoints: 100.0,
    options: [],
    unit: '%',
    pointsLabel: 'Marks (%)',
    pointsHint: 'e.g. 78.5',
  );

  static const all = [
    standard,
    thirds,
    whole,
    fourThree,
    fourFive,
    five,
    ten,
    twelve,
    twenty,
    percentage,
  ];

  /// A scale whose highest score the student chooses (up to 100).
  static const customId = 'custom';
  static const customMaxLimit = 100.0;

  static GradingScale custom(double max) => GradingScale(
    id: customId,
    name: 'Custom · out of ${formatMax(max)}',
    summary: 'You choose the highest score, e.g. 12, 20 or 100',
    maxPoints: max,
    options: const [],
    pointsLabel: 'Score (out of ${formatMax(max)})',
    pointsHint: 'e.g. ${formatMax(max * 0.8)}',
  );

  static GradingScale byId(String? id, {double? customMax}) {
    if (id == customId) {
      final m = customMax;
      return custom(m != null && m > 0 && m <= customMaxLimit ? m : 10);
    }
    return all.firstWhere((s) => s.id == id, orElse: () => standard);
  }
}

/// 4.0 -> "4.0", 3.7 -> "3.7", 3.67 -> "3.67", 50.25 -> "50.25"
String formatPoints(double p) {
  var s = p.toStringAsFixed(2);
  if (s.endsWith('0')) s = s.substring(0, s.length - 1);
  return s;
}

/// 12.0 -> "12", 4.3 -> "4.3", 4.25 -> "4.25"
String formatMax(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : formatPoints(v);

/// "3.57", or "—" when there is no GPA yet.
String formatGpa(double? gpa) => gpa == null ? '—' : gpa.toStringAsFixed(2);

/// Like [formatGpa], but adds "%" on a percentage scale.
String formatGpaIn(GradingScale scale, double? gpa) =>
    gpa == null ? '—' : '${gpa.toStringAsFixed(2)}${scale.unit}';
