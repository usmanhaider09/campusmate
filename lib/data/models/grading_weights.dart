/// How much each part of a course counts towards its total. The five numbers
/// add up to 100.
class GradingWeights {
  const GradingWeights({
    this.assignments = 0,
    this.quizzes = 0,
    this.midterm = 0,
    this.finalExam = 0,
    this.attendance = 0,
  });

  final double assignments;
  final double quizzes;
  final double midterm;
  final double finalExam;
  final double attendance;

  double get sum => assignments + quizzes + midterm + finalExam + attendance;

  /// False until the teacher has chosen the weights.
  bool get isSet => sum > 0;

  factory GradingWeights.fromMap(Map<String, dynamic> data) {
    double n(String key) => (data[key] as num?)?.toDouble() ?? 0;
    return GradingWeights(
      assignments: n('assignments'),
      quizzes: n('quizzes'),
      midterm: n('midterm'),
      finalExam: n('finalExam'),
      attendance: n('attendance'),
    );
  }

  Map<String, dynamic> toMap() => {
    'assignments': assignments,
    'quizzes': quizzes,
    'midterm': midterm,
    'finalExam': finalExam,
    'attendance': attendance,
  };
}
