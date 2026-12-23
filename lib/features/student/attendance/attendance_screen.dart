import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/hero_colors.dart';
import '../../../core/utils/attendance_calculator.dart';
import '../../../core/utils/color_utils.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/course.dart';
import '../courses/course_providers.dart';
import '../courses/schedule_providers.dart';
import '../courses/semester_sheet.dart';
import 'attendance_providers.dart';
import 'attendance_widgets.dart';
import 'official_attendance_provider.dart';

/// One course in the attendance list: the student's own course, or a joined
/// university course whose attendance the teacher marks.
class _Row {
  const _Row({
    required this.code,
    required this.name,
    required this.color,
    required this.summary,
    required this.route,
    this.recordRoute,
    this.official = false,
    this.countsInOverall = true,
  });

  final String code;
  final String name;
  final Color color;
  final AttendanceSummary summary;
  final String route;

  /// Where "Record class" goes (own courses only).
  final String? recordRoute;
  final bool official;

  /// False for an official course the student also added by hand, so the
  /// same classes are not counted twice in the overall figure.
  final bool countsInOverall;

  String get codeKey => code.trim().toUpperCase();
}

const _severity = {
  AttendanceLevel.critical: 0,
  AttendanceLevel.warning: 1,
  AttendanceLevel.safe: 2,
  AttendanceLevel.noData: 3,
};

class AttendanceScreen extends ConsumerWidget {
  const AttendanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coursesAsync = ref.watch(coursesProvider);
    final recordsAsync = ref.watch(attendanceProvider);

    Widget body;
    if (coursesAsync.hasError || recordsAsync.hasError) {
      body = EmptyState(
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load your attendance",
        message: 'Check your connection, and that the latest firestore.rules are published.',
        actionLabel: 'Try again',
        onAction: () {
          ref.invalidate(coursesProvider);
          ref.invalidate(attendanceProvider);
        },
      );
    } else {
      final courses = coursesAsync.value;
      final records = recordsAsync.value;
      body = (courses == null || records == null)
          ? const LoadingIndicator(message: 'Loading your attendance…')
          : _content(context, ref, courses, records);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Attendance')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/student/attendance/new'),
        icon: const Icon(Icons.add),
        label: const Text('Record attendance'),
      ),
      body: body,
    );
  }

  Widget _content(
    BuildContext context,
    WidgetRef ref,
    List<Course> allCourses,
    List<AttendanceRecord> records,
  ) {
    final semester = ref.watch(selectedSemesterProvider);
    final threshold = ref.watch(attendanceThresholdProvider);
    final official = ref.watch(officialAttendanceProvider);

    final courses = allCourses.where((c) => c.semester == semester).toList();
    final officialInSem = official
        .where((o) => o.course.semester == semester)
        .toList();
    final totalCourses = courses.length + officialInSem.length;

    final counts = <String, int>{};
    for (final c in allCourses) {
      counts[c.semester] = (counts[c.semester] ?? 0) + 1;
    }
    for (final o in official) {
      counts[o.course.semester] = (counts[o.course.semester] ?? 0) + 1;
    }

    final header = _SemesterButton(
      label: semester,
      summary: totalCourses == 0
          ? 'No courses yet'
          : '$totalCourses ${totalCourses == 1 ? 'course' : 'courses'}',
      onTap: () async {
        final picked = await showSemesterSheet(
          context,
          selected: semester,
          counts: counts,
        );
        if (picked != null) {
          ref.read(selectedSemesterProvider.notifier).select(picked);
        }
      },
    );

    if (totalCourses == 0) {
      return Column(
        children: [
          Padding(padding: const EdgeInsets.all(AppSpacing.md), child: header),
          Expanded(
            child: EmptyState(
              icon: Icons.fact_check_outlined,
              title: 'No courses in $semester',
              message: 'Attendance is tracked per course. Add a course first, or join one with your teacher\'s code, then record your classes.',
              actionLabel: 'Add a course',
              onAction: () => context.push('/student/courses/new'),
            ),
          ),
        ],
      );
    }

    final byCourse = <String, List<AttendanceRecord>>{};
    for (final r in records) {
      byCourse.putIfAbsent(r.courseId, () => []).add(r);
    }
    final ownCodes = {for (final c in courses) c.codeKey};

    final rows =
        [
          for (final c in courses)
            _Row(
              code: c.code,
              name: c.name,
              color: c.color,
              summary: AttendanceSummary.fromRecords(
                byCourse[c.id] ?? const [],
                threshold,
              ),
              route: '/student/attendance/course/${c.id}',
              recordRoute: '/student/attendance/new?course=${c.id}',
            ),
          for (final o in officialInSem)
            _Row(
              code: o.course.code,
              name: o.course.name,
              color: o.course.toScheduleCourse().color,
              summary: AttendanceSummary.fromRecords(o.records, threshold),
              route: '/student/more/university/${o.course.id}',
              official: true,
              countsInOverall: !ownCodes.contains(o.course.codeKey),
            ),
        ]..sort((a, b) {
          final bySeverity = _severity[a.summary.level]!.compareTo(
            _severity[b.summary.level]!,
          );
          return bySeverity != 0 ? bySeverity : a.codeKey.compareTo(b.codeKey);
        });

    var overall = AttendanceSummary(thresholdPercent: threshold);
    for (final r in rows) {
      if (r.countsInOverall) overall = overall + r.summary;
    }
    final attention = rows
        .where(
          (r) =>
              r.countsInOverall &&
              (r.summary.level == AttendanceLevel.critical ||
                  r.summary.level == AttendanceLevel.warning),
        )
        .length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        110,
      ),
      children: staggered(
        [
          header,
          _OverallCard(
            summary: overall,
            attention: attention,
            threshold: threshold,
            onThresholdTap: () => showThresholdSheet(context),
          ),
          for (final r in rows)
            _CourseTile(
              row: r,
              onTap: () => context.push(r.route),
              onRecord: r.recordRoute == null
                  ? null
                  : () => context.push(r.recordRoute!),
            ),
        ],
        startMs: 40,
        stepMs: 60,
        gap: AppSpacing.md - 2,
      ),
    );
  }
}

class _SemesterButton extends StatelessWidget {
  const _SemesterButton({
    required this.label,
    required this.summary,
    required this.onTap,
  });

  final String label;
  final String summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.calendar_month_outlined, color: scheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.titleSmall),
                Text(summary, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          Icon(Icons.expand_more, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}

class _OverallCard extends StatelessWidget {
  const _OverallCard({
    required this.summary,
    required this.attention,
    required this.threshold,
    required this.onThresholdTap,
  });

  final AttendanceSummary summary;
  final int attention;
  final int threshold;
  final VoidCallback onThresholdTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hero = HeroColors.of(context);
    final level = summary.level;

    return AppCard(
      color: hero.background,
      radius: 28,
      padding: const EdgeInsets.all(AppSpacing.lg - 2),
      child: Stack(
        children: [
          Positioned(
            right: -40,
            top: -50,
            child: Container(
              height: 150,
              width: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hero.circle,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AttendanceRing(
                    size: 96,
                    stroke: 10,
                    percent: summary.percentage,
                    color: levelColor(context, level),
                    trackColor: hero.track,
                    child: Text(
                      formatPercent(summary.percentage),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: hero.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md + 2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'OVERALL ATTENDANCE',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: hero.muted,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          summary.hasData
                              ? '${summary.attended} of ${summary.eligible} classes attended'
                              : 'No classes recorded yet',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: hero.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          attention == 0
                              ? (summary.hasData
                                    ? 'All courses are on track.'
                                    : 'Record a class to get started.')
                              : '$attention ${attention == 1 ? 'course needs' : 'courses need'} attention.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: hero.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              GestureDetector(
                onTap: onThresholdTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: hero.soft,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.flag_outlined, size: 16, color: hero.ink),
                      const SizedBox(width: 6),
                      Text(
                        'Minimum $threshold%',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: hero.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(Icons.edit_outlined, size: 14, color: hero.muted),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CourseTile extends StatelessWidget {
  const _CourseTile({
    required this.row,
    required this.onTap,
    required this.onRecord,
  });

  final _Row row;
  final VoidCallback onTap;

  /// Null for an official course: the teacher marks its attendance.
  final VoidCallback? onRecord;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final summary = row.summary;
    final level = summary.level;
    final color = levelColor(context, level);
    final strong = shade(row.color, isDark ? 0.74 : 0.30);

    return AppCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 5, color: row.color),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AttendanceRing(
                      size: 68,
                      stroke: 7,
                      percent: summary.percentage,
                      color: level == AttendanceLevel.noData
                          ? scheme.outline
                          : color,
                      trackColor: scheme.outline.withValues(alpha: 0.5),
                      child: Text(
                        formatPercent(summary.percentage),
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row.code.toUpperCase(),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: strong,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                          Text(
                            row.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              LevelBadge(level: level),
                              if (row.official)
                                const StatusBadge(
                                  label: 'Official',
                                  tone: BadgeTone.info,
                                  icon: Icons.verified_outlined,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  summary.message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: level == AttendanceLevel.noData
                        ? scheme.onSurfaceVariant
                        : color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                AttendanceStatRow(summary: summary),
                const SizedBox(height: 4),
                if (onRecord != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: onRecord,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Record class'),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_outlined,
                            size: 16,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Marked by your teacher',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
