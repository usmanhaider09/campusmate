import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/gpa_calculator.dart';
import '../../../core/utils/grading_scales.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/grade_record.dart';
import '../courses/course_providers.dart';
import 'gpa_providers.dart';

/// Semester GPA and CGPA on the Home screen. Shown only once at least one
/// graded course exists, so it never displays made-up numbers.
class GpaOverviewSection extends ConsumerWidget {
  const GpaOverviewSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final grades = ref.watch(gradesProvider).value ?? const <GradeRecord>[];
    final scale = ref.watch(gradingScaleProvider);
    final semester = ref.watch(selectedSemesterProvider);

    final cumulative = calculateGpa(grades, scale);
    if (!cumulative.hasGpa) return const SizedBox.shrink();

    final current = calculateGpa(
      grades.where((g) => g.semester == semester),
      scale,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Your GPA',
          actionLabel: 'Open',
          onAction: () => context.go('/student/more/gpa'),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md + 2),
          onTap: () => context.go('/student/more/gpa'),
          child: Row(
            children: [
              Expanded(
                child: _Number(
                  label: semester,
                  value: formatGpaIn(scale, current.gpa),
                  caption: current.hasGpa
                      ? '${current.credits} credits'
                      : 'No grades yet',
                ),
              ),
              Container(
                width: 1,
                height: 56,
                margin: const EdgeInsets.symmetric(horizontal: 14),
                color: scheme.outline,
              ),
              Expanded(
                child: _Number(
                  label: 'CGPA',
                  value: formatGpaIn(scale, cumulative.gpa),
                  caption: '${cumulative.credits} credits',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Planning estimate, not an official result.',
          style: theme.textTheme.labelSmall,
        ),
      ],
    );
  }
}

class _Number extends StatelessWidget {
  const _Number({
    required this.label,
    required this.value,
    required this.caption,
  });

  final String label;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelMedium,
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.headlineMedium?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        Text(caption, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
