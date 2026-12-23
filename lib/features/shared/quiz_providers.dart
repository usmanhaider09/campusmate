import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/quiz.dart';
import '../../data/repositories/quiz_repository.dart';
import '../auth/auth_controller.dart';

/// Identifies one quiz of one course.
typedef QuizKey = ({String courseId, String quizId});

final quizzesProvider = StreamProvider.autoDispose.family<List<Quiz>, String>((
  ref,
  courseId,
) {
  return ref.watch(quizRepositoryProvider).watchQuizzes(courseId);
});

/// Everyone's marks in one quiz (for the teacher).
final quizResultsProvider = StreamProvider.autoDispose
    .family<List<QuizResult>, QuizKey>((ref, key) {
      return ref
          .watch(quizRepositoryProvider)
          .watchResults(key.courseId, key.quizId);
    });

/// The signed-in student's own marks in one quiz.
final myQuizResultProvider = StreamProvider.autoDispose
    .family<QuizResult?, QuizKey>((ref, key) {
      final uid = ref.watch(authControllerProvider).user?.uid;
      if (uid == null) return Stream.value(null);
      return ref
          .watch(quizRepositoryProvider)
          .watchMyResult(key.courseId, key.quizId, uid);
    });
