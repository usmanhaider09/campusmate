import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/assignment_status.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/assignment.dart';
import 'assignment_providers.dart';

/// Shows a course's assignments on the course detail screen.
class CourseAssignmentsSection extends ConsumerWidget {
  const CourseAssignmentsSection({super.key, required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = DateTime.now();

    final all = ref.watch(assignmentsProvider).value ?? const <Assignment>[];
    final mine = all.where((a) => a.courseId == courseId).toList();
    final open = mine.where((a) => !a.isCompleted).toList()
      ..sort((x, y) => x.dueAt.compareTo(y.dueAt));
    final doneCount = mine.length - open.length;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md + 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Assignments', style: theme.textTheme.titleMedium),
              ),
              if (mine.isNotEmpty)
                Text(
                  '$doneCount of ${mine.length} done',
                  style: theme.textTheme.labelMedium,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (mine.isEmpty) ...[
            Text(
              'No assignments for this course yet.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Add assignment',
              icon: Icons.add,
              variant: AppButtonVariant.secondary,
              expand: false,
              onPressed: () =>
                  context.push('/student/assignments/new?course=$courseId'),
            ),
          ] else ...[
            if (open.isEmpty)
              Row(
                children: [
                  Icon(Icons.task_alt, color: scheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'All caught up for this course.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              )
            else
              for (final a in open.take(3)) ...[
                _Row(assignment: a, now: now),
                const SizedBox(height: 8),
              ],
            const SizedBox(height: 4),
            Row(
              children: [
                TextButton(
                  onPressed: () => context.go('/student/assignments'),
                  child: const Text('View all'),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () =>
                      context.push('/student/assignments/new?course=$courseId'),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.assignment, required this.now});

  final Assignment assignment;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final overdue = statusOf(assignment, now) == AssignmentStatus.overdue;

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: () => context.push('/student/assignments/${assignment.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              overdue ? Icons.error_outline : Icons.radio_button_unchecked,
              size: 20,
              color: overdue ? scheme.error : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    assignment.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    dueLabel(assignment, now),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: overdue ? scheme.error : null,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
