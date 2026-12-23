import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/assignment_status.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/assignment.dart';
import '../../../data/models/course.dart';
import '../assignments/assignment_card.dart';
import '../assignments/assignment_providers.dart';
import '../assignments/official_tasks_provider.dart';
import '../courses/course_providers.dart';

/// One upcoming deadline: the student's own assignment or a teacher's.
class _Deadline {
  const _Deadline({
    required this.dueAt,
    required this.title,
    required this.courseCode,
    required this.dueText,
    required this.overdue,
    required this.route,
    required this.badge,
  });

  final DateTime dueAt;
  final String title;
  final String courseCode;
  final String dueText;
  final bool overdue;
  final String route;
  final StatusBadge badge;
}

/// "Coming up": the next few open assignments, on the Home screen.
class UpcomingDeadlinesSection extends ConsumerWidget {
  const UpcomingDeadlinesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = DateTime.now();

    final all = ref.watch(assignmentsProvider).value ?? const <Assignment>[];
    final courses = ref.watch(coursesProvider).value ?? const <Course>[];
    final courseById = {for (final c in courses) c.id: c};
    final official = ref.watch(officialTasksProvider);

    final open = <_Deadline>[
      for (final a in all)
        if (!a.isCompleted)
          _Deadline(
            dueAt: a.dueAt,
            title: a.title,
            courseCode: courseById[a.courseId]?.code.toUpperCase() ?? 'Course',
            dueText: dueLabel(a, now),
            overdue: statusOf(a, now) == AssignmentStatus.overdue,
            route: '/student/assignments/${a.id}',
            badge: statusOf(a, now) == AssignmentStatus.overdue
                ? const StatusBadge(
                    label: 'Overdue',
                    tone: BadgeTone.danger,
                    icon: Icons.error_outline,
                  )
                : StatusBadge(
                    label: a.priority.label,
                    tone: priorityTone(a.priority),
                    icon: priorityIcon(a.priority),
                  ),
          ),
      for (final t in official)
        if (!t.isDone)
          _Deadline(
            dueAt: t.assignment.dueAt,
            title: t.assignment.title,
            courseCode: t.courseCode.toUpperCase(),
            dueText: t.dueLabel(now),
            overdue: t.statusAt(now) == AssignmentStatus.overdue,
            route: t.route,
            badge: t.statusAt(now) == AssignmentStatus.overdue
                ? const StatusBadge(
                    label: 'Overdue',
                    tone: BadgeTone.danger,
                    icon: Icons.error_outline,
                  )
                : const StatusBadge(
                    label: 'Official',
                    tone: BadgeTone.info,
                    icon: Icons.verified_outlined,
                  ),
          ),
    ]..sort((x, y) => x.dueAt.compareTo(y.dueAt));

    final hasAny = all.isNotEmpty || official.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Coming up',
          actionLabel: hasAny ? 'See all' : null,
          onAction: () => context.go('/student/assignments'),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (!hasAny)
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg - 4),
            onTap: () => context.push('/student/assignments/new'),
            child: Row(
              children: [
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.assignment_outlined, color: scheme.primary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Track your deadlines',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Add your first assignment.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.add_circle_outline, color: scheme.primary),
              ],
            ),
          )
        else if (open.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg - 4),
            child: Row(
              children: [
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: scheme.secondary.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.celebration_outlined,
                    color: scheme.secondary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "You're all caught up",
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'No pending assignments.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < open.length && i < 3; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _DeadlineTile(deadline: open[i]),
          ],
      ],
    );
  }
}

class _DeadlineTile extends StatelessWidget {
  const _DeadlineTile({required this.deadline});

  final _Deadline deadline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final d = deadline;
    final accent = d.overdue ? scheme.error : scheme.primary;

    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => context.push(d.route),
      child: Row(
        children: [
          Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Text(
                  monthShort(d.dueAt).toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: accent,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  '${d.dueAt.day}',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: accent,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  '${d.courseCode} · ${d.dueText}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: d.overdue ? scheme.error : null,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          d.badge,
        ],
      ),
    );
  }
}
