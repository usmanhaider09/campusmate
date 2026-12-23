import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/hero_colors.dart';
import '../../../core/utils/assignment_status.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/assignment.dart';
import '../../../data/models/course.dart';
import '../courses/course_providers.dart';
import 'assignment_actions.dart';
import 'assignment_card.dart';
import 'assignment_providers.dart';

class AssignmentDetailScreen extends ConsumerStatefulWidget {
  const AssignmentDetailScreen({super.key, required this.assignmentId});

  final String assignmentId;

  @override
  ConsumerState<AssignmentDetailScreen> createState() =>
      _AssignmentDetailScreenState();
}

class _AssignmentDetailScreenState
    extends ConsumerState<AssignmentDetailScreen> {
  bool _deleting = false;

  Future<void> _delete(Assignment a) async {
    final router = GoRouter.of(context);

    setState(() => _deleting = true);

    final deleted = await deleteAssignmentWithConfirm(context, a);

    if (deleted) {
      router.pop();
    } else if (mounted) {
      setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final courses = ref.watch(coursesProvider).value ?? const <Course>[];

    return ref
        .watch(assignmentsProvider)
        .when(
          loading: () =>
              Scaffold(appBar: AppBar(), body: const LoadingIndicator()),
          error: (error, stack) => Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.cloud_off_outlined,
              title: "Couldn't load this assignment",
              message: 'Check your connection and try again.',
            ),
          ),
          data: (list) {
            final matches = list.where((a) => a.id == widget.assignmentId);

            if (matches.isEmpty) {
              if (_deleting) {
                return const Scaffold(body: SizedBox.shrink());
              }

              return Scaffold(
                appBar: AppBar(),
                body: EmptyState(
                  icon: Icons.search_off,
                  title: 'Assignment not found',
                  message: 'It may have been deleted.',
                  actionLabel: 'Back to assignments',
                  onAction: () => context.pop(),
                ),
              );
            }

            final a = matches.first;
            Course? course;

            for (final c in courses) {
              if (c.id == a.courseId) course = c;
            }

            return _buildDetail(context, a, course);
          },
        );
  }

  Widget _buildDetail(BuildContext context, Assignment a, Course? course) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = DateTime.now();
    final status = statusOf(a, now);
    final done = status == AssignmentStatus.completed;
    final overdue = status == AssignmentStatus.overdue;
    final hero = HeroColors.of(context);

    final (statusLabel, statusIcon) = switch (status) {
      AssignmentStatus.completed => ('Done', Icons.check_circle_rounded),
      AssignmentStatus.overdue => ('Overdue', Icons.error_rounded),
      AssignmentStatus.pending => ('Pending', Icons.schedule_rounded),
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Assignment'),
        actions: [
          IconButton(
            tooltip: 'Edit assignment',
            icon: const Icon(Icons.edit_outlined),
            onPressed: _deleting
                ? null
                : () => context.push('/student/assignments/${a.id}/edit'),
          ),
          IconButton(
            tooltip: 'Delete assignment',
            icon: const Icon(Icons.delete_outline),
            onPressed: _deleting ? null : () => _delete(a),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md - 4,
          ),
          child: AppButton(
            label: done ? 'Move back to pending' : 'Mark as complete',
            icon: done ? Icons.undo_rounded : Icons.check_rounded,
            variant: done
                ? AppButtonVariant.secondary
                : AppButtonVariant.primary,
            onPressed: _deleting
                ? null
                : () => setAssignmentDone(context, a, !a.isCompleted),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: staggered(
          [
            // Assignment header card
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: hero.background,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: course?.color ?? hero.accent,
                  width: 2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _GlassPill(
                        text: course?.code.toUpperCase() ?? 'Unknown course',
                      ),
                      const Spacer(),
                      _GlassPill(text: statusLabel, icon: statusIcon),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    a.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: hero.ink,
                      decoration: done ? TextDecoration.lineThrough : null,
                      decorationColor: hero.muted,
                    ),
                  ),
                  if (course != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      course.name,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: hero.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Due date card
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md + 4),
              child: Row(
                children: [
                  Container(
                    height: 52,
                    width: 52,
                    decoration: BoxDecoration(
                      color: (overdue ? scheme.error : scheme.primary)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      overdue ? Icons.error_outline : Icons.event_outlined,
                      color: overdue ? scheme.error : scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatFullDate(a.dueAt),
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Due at ${formatTime(a.dueAt)}',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          dueLabel(a, now),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: overdue
                                ? scheme.error
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Assignment details
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md + 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Details', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.md),
                  _InfoRow(
                    icon: Icons.flag_outlined,
                    label: 'Priority',
                    trailing: StatusBadge(
                      label: a.priority.label,
                      tone: priorityTone(a.priority),
                      icon: priorityIcon(a.priority),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md - 4),
                  _InfoRow(
                    icon: Icons.notifications_active_outlined,
                    label: 'Reminder',
                    value: done ? 'Not needed' : reminderSummary(a),
                  ),
                  if (a.createdAt != null) ...[
                    const SizedBox(height: AppSpacing.md - 4),
                    _InfoRow(
                      icon: Icons.history,
                      label: 'Added',
                      value: formatShortDate(a.createdAt!),
                    ),
                  ],
                  if (a.completedAt != null && done) ...[
                    const SizedBox(height: AppSpacing.md - 4),
                    _InfoRow(
                      icon: Icons.check_circle_outline,
                      label: 'Completed',
                      value:
                          '${formatShortDate(a.completedAt!)}, ${formatTime(a.completedAt!)}',
                    ),
                  ],
                ],
              ),
            ),

            // Description
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md + 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Description', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    a.description.isEmpty
                        ? 'No description added.'
                        : a.description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: a.description.isEmpty
                          ? scheme.onSurfaceVariant
                          : scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),

            // Completion information
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                "Marking complete only updates your planner. It doesn't submit work to your university.",
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
          startMs: 50,
          gap: AppSpacing.md,
        ),
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.text, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final hero = HeroColors.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: hero.soft,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: hero.ink),
            const SizedBox(width: 6),
          ],
          Text(
            text,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: hero.ink,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    this.value,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String? value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 12),
        Text(label, style: theme.textTheme.bodyMedium),
        const SizedBox(width: 12),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child:
                trailing ??
                Text(
                  value ?? '',
                  textAlign: TextAlign.end,
                  style: theme.textTheme.titleSmall,
                ),
          ),
        ),
      ],
    );
  }
}
