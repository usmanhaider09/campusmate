import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/marks_to_grade.dart';
import '../../../core/widgets/widgets.dart';
import '../../shared/course_total_breakdown.dart';
import '../../shared/grading_providers.dart';
import '../gpa/gpa_providers.dart';

String _fmt(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

/// The student's own total in a course, worked out from the teacher's
/// weights. It is hidden until the teacher has set the weights.
class CourseTotalSection extends ConsumerWidget {
  const CourseTotalSection({super.key, required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final my = ref.watch(myTotalProvider(courseId));
    if (my == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scale = ref.watch(gradingScaleProvider);
    final total = my.total;
    final percent = total.percent;
    final converted = percent == null
        ? null
        : gradeFromMarks(marks: percent, outOf: 100, scale: scale);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Course total'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (percent == null)
                Text(
                  'Nothing is marked yet, so there is no total.',
                  style: theme.textTheme.bodyMedium,
                )
              else ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${total.pointsSoFar.toStringAsFixed(1)} / ${_fmt(total.totalWeight)}',
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        total.isComplete ? 'final total' : 'earned so far',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(
                    value:
                        (total.totalWeight == 0
                                ? 0
                                : total.pointsSoFar / total.totalWeight)
                            .clamp(0, 1)
                            .toDouble(),
                    minHeight: 8,
                  ),
                ),
                if (converted != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    total.isComplete
                        ? 'In your GPA calculator: ${describeConverted(converted, scale)} (${scale.name})'
                        : 'If you keep this level on the rest: ${describeConverted(converted, scale)} (${scale.name})',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
              ],
              CourseTotalBreakdown(total: total),
            ],
          ),
        ),
      ],
    );
  }
}
