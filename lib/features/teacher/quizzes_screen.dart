import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/time_format.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/quiz.dart';
import '../../data/repositories/course_records_repository.dart';
import '../../data/repositories/quiz_repository.dart';
import '../shared/quiz_providers.dart';
import 'teacher_providers.dart';

/// The quizzes of one course. (The midterm and final papers are separate:
/// see the Papers screen.)
class QuizzesScreen extends ConsumerWidget {
  const QuizzesScreen({super.key, required this.courseId});

  final String courseId;

  Future<void> _delete(BuildContext context, WidgetRef ref, Quiz quiz) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete this quiz?',
      message:
          '"${quiz.title}" and every student\'s marks in it will be removed.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(quizRepositoryProvider).deleteQuiz(courseId, quiz.id);
    } on AppException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final quizzes = ref.watch(quizzesProvider(courseId));
    final course = courseById(ref.watch(myCoursesProvider).value, courseId);

    return Scaffold(
      appBar: AppBar(title: const Text('Quizzes')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/teacher/courses/$courseId/quizzes/new'),
        icon: const Icon(Icons.add),
        label: const Text('New quiz'),
      ),
      body: quizzes.when(
        loading: () => const LoadingIndicator(),
        error: (error, stack) => const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load quizzes",
          message: 'Check your connection, and that the latest firestore.rules are published.',
        ),
        data: (all) {
          final list = all.where((q) => !q.isPaper).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md + 4,
              AppSpacing.md,
              AppSpacing.md + 4,
              96,
            ),
            children: [
              if (course != null) ...[
                Text(
                  '${course.code.toUpperCase()} · ${course.name}',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              Text(
                'Quizzes only. The midterm and final papers have their own page: Papers.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              if (list.isEmpty)
                const EmptyState(
                  icon: Icons.quiz_outlined,
                  title: 'No quizzes yet',
                  message: 'Tap New quiz, then enter each student\'s marks. Students see their own marks in the course.',
                )
              else
                for (var i = 0; i < list.length; i++) ...[
                  Reveal(
                    key: ValueKey(list[i].id),
                    delay: Duration(milliseconds: (i < 8 ? i : 8) * 40),
                    child: _QuizCard(
                      quiz: list[i],
                      onTap: () => context.push(
                        '/teacher/courses/$courseId/quizzes/${list[i].id}/results',
                      ),
                      onEdit: () => context.push(
                        '/teacher/courses/$courseId/quizzes/${list[i].id}/edit',
                      ),
                      onDelete: () => _delete(context, ref, list[i]),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md - 4),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({
    required this.quiz,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final Quiz quiz;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = AppTints.sky;

    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              color: tint.background(context),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.quiz_outlined, color: tint.ink(context)),
          ),
          const SizedBox(width: AppSpacing.md - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(quiz.title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  formatShortDate(quiz.date),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                StatusBadge(
                  label: '${formatMarks(quiz.maxMarks)} marks',
                  tone: BadgeTone.info,
                  icon: Icons.grade_outlined,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Tap to enter marks',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          Column(
            children: [
              IconButton(
                tooltip: 'Edit quiz',
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
              IconButton(
                tooltip: 'Delete quiz',
                icon: const Icon(Icons.delete_outline),
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
