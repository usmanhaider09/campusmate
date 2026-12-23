import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/assignment_status.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/assignment.dart';
import '../../../data/models/course.dart';

BadgeTone priorityTone(AssignmentPriority p) => switch (p) {
  AssignmentPriority.high => BadgeTone.danger,
  AssignmentPriority.medium => BadgeTone.warning,
  AssignmentPriority.low => BadgeTone.neutral,
};

IconData priorityIcon(AssignmentPriority p) => switch (p) {
  AssignmentPriority.high => Icons.keyboard_double_arrow_up_rounded,
  AssignmentPriority.medium => Icons.drag_handle_rounded,
  AssignmentPriority.low => Icons.keyboard_arrow_down_rounded,
};

class AssignmentCard extends StatelessWidget {
  const AssignmentCard({
    super.key,
    required this.assignment,
    required this.course,
    required this.now,
    required this.onTap,
    required this.onToggle,
  });

  final Assignment assignment;
  final Course? course;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final a = assignment;

    final status = statusOf(a, now);
    final done = status == AssignmentStatus.completed;
    final overdue = status == AssignmentStatus.overdue;
    final soon = isDueSoon(a, now);
    final courseColor = course?.color ?? scheme.primary;

    final dueColor = overdue
        ? scheme.error
        : soon
        ? StatusColors.warning(context)
        : scheme.onSurfaceVariant;
    final dueIcon = overdue
        ? Icons.error_outline
        : done
        ? Icons.check_circle_outline
        : Icons.schedule;

    final reminderOn =
        !done && a.reminderAt != null && a.reminderAt!.isAfter(now);

    return AppCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 5,
              color: done ? courseColor.withValues(alpha: 0.35) : courseColor,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 14, 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CheckCircle(done: done, overdue: overdue, onTap: onToggle),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  height: 8,
                                  width: 8,
                                  decoration: BoxDecoration(
                                    color: courseColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    course?.code.toUpperCase() ??
                                        'Unknown course',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.6,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              a.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontSize: 15,
                                decoration: done
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: done
                                    ? scheme.onSurfaceVariant
                                    : scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(dueIcon, size: 15, color: dueColor),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    dueLabel(a, now),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: dueColor,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                            if (!done) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  StatusBadge(
                                    label: a.priority.label,
                                    tone: priorityTone(a.priority),
                                    icon: priorityIcon(a.priority),
                                  ),
                                  if (reminderOn)
                                    const StatusBadge(
                                      label: 'Reminder',
                                      tone: BadgeTone.info,
                                      icon: Icons.notifications_active_outlined,
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckCircle extends StatelessWidget {
  const _CheckCircle({
    required this.done,
    required this.overdue,
    required this.onTap,
  });

  final bool done;
  final bool overdue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ring = done
        ? scheme.primary
        : overdue
        ? scheme.error
        : scheme.onSurfaceVariant.withValues(alpha: 0.55);

    return Semantics(
      button: true,
      label: done ? 'Mark as pending' : 'Mark as done',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            height: 28,
            width: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? scheme.primary : Colors.transparent,
              border: Border.all(color: ring, width: 2),
              boxShadow: done
                  ? [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.30),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: AnimatedScale(
              scale: done ? 1 : 0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              child: Icon(Icons.check, size: 17, color: scheme.onPrimary),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small spacing helper used by other assignment widgets.
const assignmentGap = SizedBox(height: AppSpacing.md - 4);
