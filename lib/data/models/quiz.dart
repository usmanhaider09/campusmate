import 'package:cloud_firestore/cloud_firestore.dart';

/// The ids of the two papers of a course. A course has exactly one midterm
/// paper and one final paper. Everything else in the same collection is a
/// quiz.
const paperIds = ['midterm', 'final'];

String quizKindLabel(String kind) => switch (kind) {
  'midterm' => 'Midterm paper',
  'final' => 'Final paper',
  _ => 'Quiz',
};

/// A quiz of a university course, or one of its two papers (the midterm
/// paper and the final paper).
class Quiz {
  const Quiz({
    required this.id,
    required this.courseId,
    required this.title,
    required this.date,
    required this.maxMarks,
  });

  final String id;
  final String courseId;
  final String title;
  final DateTime date;
  final double maxMarks;

  /// True for the midterm paper and the final paper.
  bool get isPaper => paperIds.contains(id);

  /// 'quiz', or 'midterm' / 'final' for the two papers.
  String get kind => isPaper ? id : 'quiz';

  factory Quiz.fromMap(String courseId, String id, Map<String, dynamic> data) {
    final ts = data['date'];
    return Quiz(
      id: id,
      courseId: courseId,
      title: (data['title'] as String?) ?? '',
      date: ts is Timestamp ? ts.toDate() : DateTime.now(),
      maxMarks: (data['maxMarks'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// One student's marks in one quiz or paper. An absent student has marks 0.
class QuizResult {
  const QuizResult({
    required this.studentUid,
    required this.marks,
    this.studentName = '',
    this.absent = false,
  });

  final String studentUid;
  final String studentName;
  final double marks;
  final bool absent;

  factory QuizResult.fromMap(String uid, Map<String, dynamic> data) {
    return QuizResult(
      studentUid: uid,
      studentName: (data['studentName'] as String?) ?? '',
      marks: (data['marks'] as num?)?.toDouble() ?? 0,
      absent: (data['absent'] as bool?) ?? false,
    );
  }
}
