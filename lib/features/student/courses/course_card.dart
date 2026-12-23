import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/color_utils.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/course.dart';
import '../attendance/attendance_sections.dart';

class CourseCard extends StatelessWidget {
  const CourseCard({
    super.key,
    required this.course,
    required this.onTap,
    this.onEdit,
  });

  final Course course;
  final VoidCallback onTap;

  /// Shows an "Edit" button on the card when set.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final accent = course.color;
    final strong = shade(accent, isDark ? 0.74 : 0.30);
    final dotFill = shade(accent, 0.38);

    return AppCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 5, color: accent),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 48,
                      width: 48,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.auto_stories_rounded, color: strong),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            course.code.toUpperCase(),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: strong,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            course.name,
                            style: theme.textTheme.titleMedium,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),

                    if (course.isSelfStudy)
                      const StatusBadge(
                        label: 'Self-study',
                        tone: BadgeTone.info,
                        icon: Icons.school_outlined,
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '${course.creditHours}',
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: strong,
                                height: 1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              course.creditHours == 1 ? 'credit' : 'credits',
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(color: scheme.outline.withValues(alpha: 0.6)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.person_outline,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        course.teacher.isEmpty
                            ? 'Teacher not added'
                            : course.teacher,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (onEdit != null) ...[
                      const SizedBox(width: 8),
                      _EditChip(color: strong, onTap: onEdit!),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                CourseAttendancePill(courseId: course.id),
                if (course.hasSchedule) ...[
                  Row(
                    children: [
                      for (var i = 0; i < 7; i++) ...[
                        _DayDot(
                          letter: Course.dayShort[i][0],
                          active: course.days.contains(i + 1),
                          fill: dotFill,
                        ),
                        if (i < 6) const SizedBox(width: 6),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(
                        Icons.schedule,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Text(course.timeLabel, style: theme.textTheme.labelLarge),
                      if (course.room.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        Icon(
                          Icons.meeting_room_outlined,
                          size: 16,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            course.room,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge,
                          ),
                        ),
                      ],
                    ],
                  ),
                ] else
                  Row(
                    children: [
                      Icon(
                        Icons.schedule,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'No class times yet',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({
    required this.letter,
    required this.active,
    required this.fill,
  });

  final String letter;
  final bool active;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      height: 28,
      width: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? fill : Colors.transparent,
        border: Border.all(color: active ? fill : scheme.outline),
      ),
      child: Text(
        letter,
        style: theme.textTheme.labelSmall?.copyWith(
          color: active ? Colors.white : scheme.onSurfaceVariant,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _EditChip extends StatelessWidget {
  const _EditChip({required this.color, required this.onTap});

  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      button: true,
      label: 'Edit course',
      excludeSemantics: true,
      child: Material(
        color: color.withValues(alpha: 0.12),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.edit_outlined, size: 16, color: color),
                const SizedBox(width: 6),
                Text(
                  'Edit',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
