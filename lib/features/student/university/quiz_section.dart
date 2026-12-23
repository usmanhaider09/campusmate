import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/quiz.dart';
import '../../../data/repositories/course_records_repository.dart';
import '../../shared/quiz_providers.dart';

/// The papers (midterm, final) and quizzes of a joined course, with the
/// student's own marks in each.
class QuizSection extends ConsumerWidget {
  const QuizSection({super.key, required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final quizzes = ref.watch(quizzesProvider(courseId));

    return quizzes.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: LoadingIndicator(),
      ),
      error: (error, stack) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Text(
          'Could not load quizzes and papers. Publish the latest firestore.rules.',
          style: theme.textTheme.bodyMedium,
        ),
      ),
      data: (all) {
        final papers = all.where((q) => q.isPaper).toList()
          ..sort((a, b) => a.id == 'midterm' ? -1 : 1);
        final quizzes = all.where((q) => !q.isPaper).toList();

        Widget note(String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Text(text, style: theme.textTheme.bodyMedium),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(title: 'Papers'),
            if (papers.isEmpty)
              note(
                'Your teacher has not set up the midterm or final paper yet.',
              )
            else
              for (final q in papers) ...[
                _QuizTile(quiz: q, courseId: courseId),
                const SizedBox(height: AppSpacing.md - 4),
              ],
            const SizedBox(height: AppSpacing.sm),
            const SectionHeader(title: 'Quizzes'),
            if (quizzes.isEmpty)
              note('No quizzes from your teacher yet.')
            else
              for (final q in quizzes) ...[
                _QuizTile(quiz: q, courseId: courseId),
                const SizedBox(height: AppSpacing.md - 4),
              ],
          ],
        );
      },
    );
  }
}

class _QuizTile extends ConsumerWidget {
  const _QuizTile({required this.quiz, required this.courseId});

  final Quiz quiz;
  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final tint = quiz.isPaper ? AppTints.butter : AppTints.sky;
    final result = ref
        .watch(myQuizResultProvider((courseId: courseId, quizId: quiz.id)))
        .value;

    final StatusBadge badge;
    if (result == null) {
      badge = const StatusBadge(label: 'No marks yet');
    } else if (result.absent) {
      badge = StatusBadge(
        label: 'Absent · 0 / ${formatMarks(quiz.maxMarks)}',
        tone: BadgeTone.danger,
        icon: Icons.person_off_outlined,
      );
    } else {
      badge = StatusBadge(
        label: '${formatMarks(result.marks)} / ${formatMarks(quiz.maxMarks)}',
        tone: BadgeTone.success,
        icon: Icons.grade_outlined,
      );
    }

    return AppCard(
      child: Row(
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              color: tint.background(context),
              shape: BoxShape.circle,
            ),
            child: Icon(
              quiz.isPaper ? Icons.description_outlined : Icons.quiz_outlined,
              color: tint.ink(context),
            ),
          ),
          const SizedBox(width: AppSpacing.md - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(quiz.title, style: theme.textTheme.titleMedium),
                Text(
                  formatShortDate(quiz.date),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          badge,
        ],
      ),
    );
  }
}
