import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/time_format.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/course_content.dart';
import '../../data/repositories/course_content_repository.dart';
import '../../data/repositories/course_records_repository.dart';
import 'teacher_providers.dart';

/// Official assignments of one course.
class TeacherAssignmentsScreen extends ConsumerWidget {
  const TeacherAssignmentsScreen({super.key, required this.courseId});

  final String courseId;

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    CourseAssignment a,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete this assignment?',
      message:
          'Students will no longer see "${a.title}", and everything they handed in for it is removed too.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref
          .read(courseContentRepositoryProvider)
          .deleteAssignment(courseId, a.id);
    } on AppException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final items = ref.watch(courseAssignmentsProvider(courseId));
    final course = courseById(ref.watch(myCoursesProvider).value, courseId);

    return Scaffold(
      appBar: AppBar(title: const Text('Assignments')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            context.push('/teacher/courses/$courseId/assignments/new'),
        icon: const Icon(Icons.add),
        label: const Text('Publish'),
      ),
      body: items.when(
        loading: () => const LoadingIndicator(),
        error: (error, stack) => const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load assignments",
          message: 'Check your connection, and that the latest firestore.rules are published.',
        ),
        data: (list) => ListView(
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
              const SizedBox(height: AppSpacing.md),
            ],
            if (list.isEmpty)
              const EmptyState(
                icon: Icons.assignment_outlined,
                title: 'No assignments yet',
                message: 'Tap Publish to give everyone enrolled in this course some work.',
              )
            else
              for (var i = 0; i < list.length; i++) ...[
                Reveal(
                  key: ValueKey(list[i].id),
                  delay: Duration(milliseconds: (i < 8 ? i : 8) * 40),
                  child: _AssignmentCard(
                    item: list[i],
                    onTap: () => context.push(
                      '/teacher/courses/$courseId/assignments/${list[i].id}/submissions',
                    ),
                    onEdit: () => context.push(
                      '/teacher/courses/$courseId/assignments/${list[i].id}/edit',
                    ),
                    onDelete: () => _delete(context, ref, list[i]),
                  ),
                ),
                const SizedBox(height: AppSpacing.md - 4),
              ],
          ],
        ),
      ),
    );
  }
}

class _AssignmentCard extends StatelessWidget {
  const _AssignmentCard({
    required this.item,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final CourseAssignment item;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = AppTints.lavender;
    final now = DateTime.now();

    final StatusBadge badge;
    if (item.dueAt.isBefore(now)) {
      badge = const StatusBadge(
        label: 'Past due',
        tone: BadgeTone.neutral,
        icon: Icons.history,
      );
    } else if (item.dueAt.difference(now).inHours <= 48) {
      badge = const StatusBadge(
        label: 'Due soon',
        tone: BadgeTone.warning,
        icon: Icons.schedule,
      );
    } else {
      badge = const StatusBadge(
        label: 'Upcoming',
        tone: BadgeTone.info,
        icon: Icons.event_outlined,
      );
    }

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
            child: Icon(Icons.assignment_outlined, color: tint.ink(context)),
          ),
          const SizedBox(width: AppSpacing.md - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  'Due ${formatShortDate(item.dueAt)} · ${formatTime(item.dueAt)}',
                  style: theme.textTheme.bodySmall,
                ),
                if (item.description.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    item.description,
                    style: theme.textTheme.bodyMedium,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    badge,
                    if (item.maxMarks != null)
                      StatusBadge(
                        label: '${formatMarks(item.maxMarks!)} marks',
                        tone: BadgeTone.info,
                        icon: Icons.grade_outlined,
                      ),
                    if (item.hasAttachment)
                      const StatusBadge(
                        label: 'File attached',
                        icon: Icons.attach_file,
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Tap to see who handed in',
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
                tooltip: 'Edit assignment',
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
              IconButton(
                tooltip: 'Delete assignment',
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
