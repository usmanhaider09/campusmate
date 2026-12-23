import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/attendance_calculator.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/course.dart';
import '../courses/course_providers.dart';
import 'attendance_providers.dart';
import 'attendance_widgets.dart';

AttendanceSummary _summaryFor(
  List<AttendanceRecord> records,
  String courseId,
  int threshold,
) => AttendanceSummary.fromRecords(
  records.where((r) => r.courseId == courseId),
  threshold,
);

/// A tiny "90% · Safe" pill on the course card. Shows nothing until the
/// student has recorded at least one class.
class CourseAttendancePill extends ConsumerWidget {
  const CourseAttendancePill({super.key, required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(attendanceProvider).value ?? const [];
    final threshold = ref.watch(attendanceThresholdProvider);
    final summary = _summaryFor(records, courseId, threshold);
    if (!summary.hasData) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final color = levelColor(context, summary.level);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(levelIcon(summary.level), size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            '${formatPercent(summary.percentage)} attendance · ${levelLabel(summary.level)}',
            style: theme.textTheme.labelLarge?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

/// Attendance summary on the course detail screen.
class CourseAttendanceCard extends ConsumerWidget {
  const CourseAttendanceCard({super.key, required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final records = ref.watch(attendanceProvider).value ?? const [];
    final threshold = ref.watch(attendanceThresholdProvider);
    final summary = _summaryFor(records, courseId, threshold);
    final level = summary.level;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md + 4),
      onTap: () => context.push('/student/attendance/course/$courseId'),
      child: Row(
        children: [
          AttendanceRing(
            size: 64,
            stroke: 7,
            percent: summary.percentage,
            color: level == AttendanceLevel.noData
                ? scheme.outline
                : levelColor(context, level),
            trackColor: scheme.outline.withValues(alpha: 0.5),
            child: Text(
              formatPercent(summary.percentage),
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Attendance', style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(summary.message, style: theme.textTheme.bodySmall),
                const SizedBox(height: 6),
                LevelBadge(level: level),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}

/// "Attendance" block on the Home screen: overall percentage plus the
/// courses that need attention.
class AttendanceOverviewSection extends ConsumerWidget {
  const AttendanceOverviewSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final semester = ref.watch(selectedSemesterProvider);
    final courses = (ref.watch(coursesProvider).value ?? const <Course>[])
        .where((c) => c.semester == semester)
        .toList();
    final records = ref.watch(attendanceProvider).value ?? const [];
    final threshold = ref.watch(attendanceThresholdProvider);

    if (courses.isEmpty) return const SizedBox.shrink();

    var overall = AttendanceSummary(thresholdPercent: threshold);
    final attention = <(Course, AttendanceSummary)>[];
    for (final c in courses) {
      final s = _summaryFor(records, c.id, threshold);
      overall = overall + s;
      if (s.level == AttendanceLevel.critical ||
          s.level == AttendanceLevel.warning) {
        attention.add((c, s));
      }
    }
    attention.sort(
      (a, b) => (a.$2.percentage ?? 0).compareTo(b.$2.percentage ?? 0),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Attendance',
          actionLabel: 'See all',
          onAction: () => context.go('/student/attendance'),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md + 2),
          onTap: () => context.go('/student/attendance'),
          child: Row(
            children: [
              AttendanceRing(
                size: 64,
                stroke: 7,
                percent: overall.percentage,
                color: overall.level == AttendanceLevel.noData
                    ? scheme.outline
                    : levelColor(context, overall.level),
                trackColor: scheme.outline.withValues(alpha: 0.5),
                child: Text(
                  formatPercent(overall.percentage),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      overall.hasData
                          ? '${overall.attended} of ${overall.eligible} classes attended'
                          : 'Start tracking attendance',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      overall.hasData
                          ? 'Minimum $threshold% per course'
                          : 'Record a class to see how you are doing.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
        for (final item in attention.take(2)) ...[
          const SizedBox(height: 10),
          AppCard(
            padding: const EdgeInsets.all(12),
            onTap: () =>
                context.push('/student/attendance/course/${item.$1.id}'),
            child: Row(
              children: [
                Icon(
                  levelIcon(item.$2.level),
                  color: levelColor(context, item.$2.level),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${item.$1.code.toUpperCase()} · ${formatPercent(item.$2.percentage)}',
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(item.$2.message, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
