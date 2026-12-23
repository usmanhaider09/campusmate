import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/course_total.dart';
import '../../data/models/assessment.dart';
import '../../data/models/course_content.dart';
import '../../data/models/grading_weights.dart';
import '../../data/models/quiz.dart';
import '../../data/repositories/course_records_repository.dart';
import '../../data/repositories/grading_repository.dart';
import '../auth/auth_controller.dart';
import '../teacher/class_summary.dart';
import '../teacher/teacher_providers.dart';
import 'assessment_providers.dart';
import 'quiz_providers.dart';

/// The weights of one course's total (all zero until the teacher sets them).
final gradingWeightsProvider = StreamProvider.autoDispose
    .family<GradingWeights, String>((ref, courseId) {
      return ref.watch(gradingRepositoryProvider).watchWeights(courseId);
    });

PartInput _assignmentInput(
  List<CourseAssignment> assignments,
  Submission? Function(String assignmentId) subOf,
) {
  return PartInput(
    items: [
      for (final a in assignments)
        ItemLine(
          label: a.title,
          marks: subOf(a.id)?.marks,
          maxMarks: a.maxMarks,
        ),
    ],
  );
}

PartInput _quizInput(
  List<Quiz> quizzes,
  String kind,
  QuizResult? Function(String quizId) resultOf,
) {
  return PartInput(
    items: [
      for (final q in quizzes)
        if (q.kind == kind)
          ItemLine(
            label: q.title,
            marks: resultOf(q.id)?.marks,
            maxMarks: q.maxMarks,
            absent: resultOf(q.id)?.absent ?? false,
          ),
    ],
  );
}

CourseTotal _totalFor({
  required GradingWeights weights,
  required List<CourseAssignment> assignments,
  required Submission? Function(String) subOf,
  required List<Quiz> quizzes,
  required QuizResult? Function(String) resultOf,
  required double? attendancePercent,
}) {
  return computeCourseTotal(
    weights: weights,
    attendancePercent: attendancePercent,
    inputs: {
      TotalPart.assignments: _assignmentInput(assignments, subOf),
      TotalPart.quizzes: _quizInput(quizzes, 'quiz', resultOf),
      TotalPart.midterm: _quizInput(quizzes, 'midterm', resultOf),
      TotalPart.finalExam: _quizInput(quizzes, 'final', resultOf),
    },
  );
}

// ---- Teacher: every student's total ----

class StudentTotal {
  const StudentTotal({
    required this.uid,
    required this.name,
    required this.number,
    required this.total,
  });

  final String uid;
  final String name;
  final String number;
  final CourseTotal total;
}

class ClassTotals {
  const ClassTotals(this.weights, this.students, this.needsTotalMarks);

  final GradingWeights weights;
  final List<StudentTotal> students;

  /// Assignments that have marks but no total marks, so they cannot count.
  final List<CourseAssignment> needsTotalMarks;
}

/// The total of every student of a course. Null while data is loading.
final classTotalsProvider = Provider.autoDispose.family<ClassTotals?, String>((
  ref,
  courseId,
) {
  final weights = ref.watch(gradingWeightsProvider(courseId)).value;
  final students = ref.watch(enrollmentsProvider(courseId)).value;
  final assignments = ref.watch(courseAssignmentsProvider(courseId)).value;
  final quizzes = ref.watch(quizzesProvider(courseId)).value;
  if (weights == null ||
      students == null ||
      assignments == null ||
      quizzes == null) {
    return null;
  }

  final subs = <String, Map<String, Submission>>{};
  for (final a in assignments) {
    final list = ref
        .watch(submissionsProvider((courseId: courseId, assignmentId: a.id)))
        .value;
    if (list == null) return null;
    subs[a.id] = {for (final s in list) s.studentUid: s};
  }

  final results = <String, Map<String, QuizResult>>{};
  for (final q in quizzes) {
    final list = ref
        .watch(quizResultsProvider((courseId: courseId, quizId: q.id)))
        .value;
    if (list == null) return null;
    results[q.id] = {for (final r in list) r.studentUid: r};
  }

  final attendance = ref.watch(classSummaryProvider(courseId));

  final needs = <CourseAssignment>[
    for (final a in assignments)
      if (a.maxMarks == null &&
          (subs[a.id] ?? const {}).values.any((s) => s.marks != null))
        a,
  ];

  return ClassTotals(weights, [
    for (final st in students)
      StudentTotal(
        uid: st.studentUid,
        name: st.studentName,
        number: st.studentNumber,
        total: _totalFor(
          weights: weights,
          assignments: assignments,
          subOf: (id) => subs[id]?[st.studentUid],
          quizzes: quizzes,
          resultOf: (id) => results[id]?[st.studentUid],
          attendancePercent: attendance[st.studentUid]?.percent?.toDouble(),
        ),
      ),
  ], needs);
});

// ---- Student: my own total ----

class MyTotal {
  const MyTotal(this.weights, this.total);

  final GradingWeights weights;
  final CourseTotal total;
}

final _myAttendanceListProvider = StreamProvider.autoDispose
    .family<List<MyAttendance>, String>((ref, courseId) {
      final uid = ref.watch(authControllerProvider).user?.uid;
      if (uid == null) return Stream.value(const <MyAttendance>[]);
      return ref
          .watch(courseRecordsRepositoryProvider)
          .watchMyAttendance(courseId, uid);
    });

/// The signed-in student's own total in a course. Null while loading, and
/// when the teacher has not set the weights yet.
final myTotalProvider = Provider.autoDispose.family<MyTotal?, String>((
  ref,
  courseId,
) {
  final weights = ref.watch(gradingWeightsProvider(courseId)).value;
  final assignments = ref.watch(courseAssignmentsProvider(courseId)).value;
  final quizzes = ref.watch(quizzesProvider(courseId)).value;
  if (weights == null ||
      !weights.isSet ||
      assignments == null ||
      quizzes == null) {
    return null;
  }

  final subs = <String, Submission?>{
    for (final a in assignments)
      a.id: ref
          .watch(mySubmissionProvider((courseId: courseId, assignmentId: a.id)))
          .value,
  };
  final results = <String, QuizResult?>{
    for (final q in quizzes)
      q.id: ref
          .watch(myQuizResultProvider((courseId: courseId, quizId: q.id)))
          .value,
  };

  final days = ref.watch(_myAttendanceListProvider(courseId)).value;
  double? attendance;
  if (days != null && days.isNotEmpty) {
    final attended = days
        .where((d) => d.status != OfficialAttendance.absent)
        .length;
    attendance = attended * 100 / days.length;
  }

  return MyTotal(
    weights,
    _totalFor(
      weights: weights,
      assignments: assignments,
      subOf: (id) => subs[id],
      quizzes: quizzes,
      resultOf: (id) => results[id],
      attendancePercent: attendance,
    ),
  );
});
