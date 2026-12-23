import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/assignment_status.dart';
import '../../../core/utils/official_task.dart';
import '../../../core/widgets/widgets.dart';

/// A teacher's assignment in the Tasks list. It is done when the student
/// has handed it in, so there is no tick box.
class OfficialTaskCard extends StatelessWidget {
  const OfficialTaskCard({
    super.key,
    required this.task,
    required this.now,
    required this.onTap,
  });

  final OfficialTask task;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final status = task.statusAt(now);
    final done = status == AssignmentStatus.completed;
    final overdue = status == AssignmentStatus.overdue;
    final soon = task.isDueSoon(now);
    final courseColor = Color(task.colorValue);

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
    final ring = done
        ? scheme.primary
        : overdue
        ? scheme.error
        : scheme.onSurfaceVariant.withValues(alpha: 0.55);

    final StatusBadge stateBadge;
    if (task.isGraded) {
      stateBadge = StatusBadge(
        label: 'Graded ${task.gradeLabel}',
        tone: BadgeTone.success,
        icon: Icons.grade_outlined,
      );
    } else if (task.isSubmitted) {
      stateBadge = task.isLate
          ? const StatusBadge(
              label: 'Submitted late',
              tone: BadgeTone.warning,
              icon: Icons.schedule,
            )
          : const StatusBadge(
              label: 'Submitted',
              tone: BadgeTone.success,
              icon: Icons.check,
            );
    } else {
      stateBadge = StatusBadge(
        label: 'Not submitted',
        tone: overdue ? BadgeTone.danger : BadgeTone.neutral,
        icon: overdue ? Icons.error_outline : Icons.upload_file_outlined,
      );
    }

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
                    Semantics(
                      label: done ? 'Handed in' : 'Not handed in',
                      excludeSemantics: true,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
                        child: Icon(
                          done
                              ? Icons.check_circle
                              : overdue
                              ? Icons.error_outline
                              : Icons.radio_button_unchecked,
                          size: 28,
                          color: ring,
                        ),
                      ),
                    ),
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
                                    task.courseCode.toUpperCase(),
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
                              task.assignment.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontSize: 15,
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
                                    task.dueLabel(now),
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
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                const StatusBadge(
                                  label: 'Official',
                                  tone: BadgeTone.info,
                                  icon: Icons.verified_outlined,
                                ),
                                stateBadge,
                              ],
                            ),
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