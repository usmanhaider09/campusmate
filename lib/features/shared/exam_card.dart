import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/utils/time_format.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/exam.dart';

/// One exam in a list, used by both the admin and the student.
class ExamCard extends StatelessWidget {
  const ExamCard({
    super.key,
    required this.exam,
    this.onTap,
    this.trailing,
    this.past = false,
  });

  final Exam exam;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// True for an exam that is already over (shown faded, no countdown).
  final bool past;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final start = exam.startsAt;

    final days = calendarDaysBetween(DateTime.now(), start);
    final countdown = days <= 0
        ? 'Today'
        : (days == 1 ? 'Tomorrow' : 'In $days days');

    final details = [
      formatShortDate(start),
      '${formatTime(start)}–${formatTime(exam.endsAt)}',
      if (exam.room.isNotEmpty) 'Room ${exam.room}',
    ].join(' · ');

    return Opacity(
      opacity: past ? 0.6 : 1,
      child: AppCard(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 56,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Column(
                children: [
                  Text(
                    '${start.day}',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                  Text(
                    monthShort(start).toUpperCase(),
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (exam.courseCode.isNotEmpty)
                    Text(
                      exam.courseCode.toUpperCase(),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  Text(exam.title, style: theme.textTheme.titleSmall),
                  Text(
                    exam.courseName,
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(details, style: theme.textTheme.bodySmall),
                  if (exam.note.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(exam.note, style: theme.textTheme.bodySmall),
                  ],
                  if (!past) ...[
                    const SizedBox(height: 8),
                    StatusBadge(
                      label: countdown,
                      tone: days <= 1 ? BadgeTone.warning : BadgeTone.info,
                      icon: Icons.schedule,
                    ),
                  ],
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
