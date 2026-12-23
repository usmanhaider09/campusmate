import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/utils/course_total.dart';

String _fmt(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

/// A course total laid out the way a teacher thinks about it: assignments,
/// quizzes, the two papers, attendance, and at the end how much is earned so
/// far out of the whole course.
class CourseTotalBreakdown extends StatelessWidget {
  const CourseTotalBreakdown({super.key, required this.total});

  final CourseTotal total;

  PartScore? _part(TotalPart p) {
    for (final x in total.parts) {
      if (x.part == p && x.weight > 0) return x;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final assignments = _part(TotalPart.assignments);
    final quizzes = _part(TotalPart.quizzes);
    final midterm = _part(TotalPart.midterm);
    final finalExam = _part(TotalPart.finalExam);
    final attendance = _part(TotalPart.attendance);
    const gap = SizedBox(height: AppSpacing.md - 4);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (assignments != null) ...[
          _PartBlock(part: assignments, emptyText: 'No assignments yet.'),
          gap,
        ],
        if (quizzes != null) ...[
          _PartBlock(part: quizzes, emptyText: 'No quizzes yet.'),
          gap,
        ],
        if (midterm != null || finalExam != null) ...[
          Text('Papers', style: theme.textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            'Only the marks of the paper count here, not assignments or quizzes.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (midterm != null) ...[
            _PartBlock(part: midterm, emptyText: 'Not set up yet.'),
            gap,
          ],
          if (finalExam != null) ...[
            _PartBlock(part: finalExam, emptyText: 'Not set up yet.'),
            gap,
          ],
        ],
        if (attendance != null) ...[_PartBlock(part: attendance), gap],
        _Summary(total: total),
      ],
    );
  }
}

class _PartBlock extends StatelessWidget {
  const _PartBlock({required this.part, this.emptyText});

  final PartScore part;
  final String? emptyText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final points = part.points;
    final percent = part.percent;
    final isAttendance = part.part == TotalPart.attendance;
    final isPaper =
        part.part == TotalPart.midterm || part.part == TotalPart.finalExam;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${totalPartLabel(part.part)} (counts ${_fmt(part.weight)})',
                style: theme.textTheme.titleSmall,
              ),
            ),
            Text(
              points == null
                  ? 'Not marked yet'
                  : '${points.toStringAsFixed(1)} / ${_fmt(part.weight)}',
              style: theme.textTheme.titleSmall?.copyWith(
                color: points == null ? theme.colorScheme.outline : null,
              ),
            ),
          ],
        ),
        if (percent != null)
          Text(
            isAttendance
                ? '${percent.toStringAsFixed(0)}% of classes attended'
                : '${percent.toStringAsFixed(1)}%${isPaper ? ' in the paper' : ' of this part'}',
            style: theme.textTheme.bodySmall,
          ),
        if (!isAttendance && part.items.isEmpty && emptyText != null)
          Text(emptyText!, style: theme.textTheme.bodySmall),
        for (final item in part.items)
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    isPaper ? 'Marks in the paper' : item.label,
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  item.text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: item.absent
                        ? theme.colorScheme.error
                        : (item.counts ? null : theme.colorScheme.outline),
                    fontWeight: item.counts || item.absent
                        ? FontWeight.w700
                        : null,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.total});

  final CourseTotal total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final percent = total.percent;
    final missing = total.notMarked;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        Row(
          children: [
            Expanded(
              child: Text('Earned so far', style: theme.textTheme.titleMedium),
            ),
            Text(
              '${total.pointsSoFar.toStringAsFixed(1)} / ${_fmt(total.totalWeight)}',
              style: theme.textTheme.titleMedium,
            ),
          ],
        ),
        if (percent != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              'Counting only the ${_fmt(total.coveredWeight)} marks that are already marked, that is ${percent.toStringAsFixed(1)}%.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            missing.isEmpty
                ? 'Everything is marked.'
                : 'Not marked yet: ${missing.map((p) => '${totalPartLabel(p.part)} (${_fmt(p.weight)})').join(', ')}.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: missing.isEmpty ? null : theme.colorScheme.error,
            ),
          ),
        ),
      ],
    );
  }
}
