import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/master_course.dart';

/// A joined university course. Used in the Courses tab and in
/// More > University courses.
class UniversityCourseCard extends StatelessWidget {
  const UniversityCourseCard({
    super.key,
    required this.course,
    required this.onTap,
    this.showBadge = false,
    this.showSchedule = false,
  });

  final MasterCourse course;
  final VoidCallback onTap;

  /// Shows a small "Official" badge next to the course code.
  final bool showBadge;

  /// Shows the class days and times under the teacher's name.
  final bool showSchedule;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint = AppTints.sky;

    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: tint.background(context),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(Icons.auto_stories_rounded, color: tint.ink(context)),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        course.code.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    if (showBadge) ...[
                      const SizedBox(width: 8),
                      const StatusBadge(
                        label: 'Official',
                        tone: BadgeTone.info,
                        icon: Icons.verified_outlined,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  course.name,
                  style: theme.textTheme.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  course.teacherName.isEmpty
                      ? course.semester
                      : '${course.teacherName} · ${course.semester}',
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (showSchedule && course.hasSchedule) ...[
                  const SizedBox(height: 4),
                  Text(
                    course.room.isEmpty
                        ? course.scheduleLabel
                        : '${course.scheduleLabel} · ${course.room}',
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}
