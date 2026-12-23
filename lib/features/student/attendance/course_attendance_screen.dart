import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/hero_colors.dart';
import '../../../core/utils/attendance_calculator.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/course.dart';
import '../../../data/repositories/attendance_repository.dart';
import '../../auth/auth_controller.dart';
import '../courses/course_providers.dart';
import 'attendance_providers.dart';
import 'attendance_widgets.dart';

class CourseAttendanceScreen extends ConsumerWidget {
  const CourseAttendanceScreen({super.key, required this.courseId});

  final String courseId;

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    AttendanceRecord record,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete this record?',
      message:
          'The ${record.status.label.toLowerCase()} entry for ${formatShortDate(record.date)} will be removed and your attendance will be recalculated.',
      confirmLabel: 'Delete',
      destructive: true,
    );

    if (!ok || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final uid = ref.read(authControllerProvider).user?.uid;

    if (uid == null) return;

    try {
      await ref.read(attendanceRepositoryProvider).delete(uid, record.id);

      messenger.showSnackBar(const SnackBar(content: Text('Record deleted')));
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coursesAsync = ref.watch(coursesProvider);
    final recordsAsync = ref.watch(attendanceProvider);

    if (coursesAsync.hasError || recordsAsync.hasError) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load attendance",
          message: 'Check your connection and try again.',
        ),
      );
    }

    final courses = coursesAsync.value;
    final records = recordsAsync.value;

    if (courses == null || records == null) {
      return Scaffold(appBar: AppBar(), body: const LoadingIndicator());
    }

    Course? course;

    for (final c in courses) {
      if (c.id == courseId) course = c;
    }

    if (course == null) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.search_off,
          title: 'Course not found',
          message: 'It may have been deleted.',
          actionLabel: 'Go back',
          onAction: () => context.pop(),
        ),
      );
    }

    final threshold = ref.watch(attendanceThresholdProvider);

    final mine = records.where((r) => r.courseId == courseId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final summary = AttendanceSummary.fromRecords(mine, threshold);

    return _buildBody(context, ref, course, mine, summary, threshold);
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    Course course,
    List<AttendanceRecord> history,
    AttendanceSummary summary,
    int threshold,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final level = summary.level;
    final hero = HeroColors.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(course.code.toUpperCase())),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            context.push('/student/attendance/new?course=${course.id}'),
        icon: const Icon(Icons.add),
        label: const Text('Record class'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          110,
        ),
        children: staggered(
          [
            // Attendance summary hero card
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg - 2),
              decoration: BoxDecoration(
                color: hero.background,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: course.color, width: 2),
              ),
              child: Row(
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
                          course.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: hero.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          summary.hasData
                              ? '${summary.attended} of ${summary.eligible} classes attended'
                              : 'No classes recorded yet',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: hero.muted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Minimum $threshold%',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: hero.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            AttendanceStatRow(summary: summary),

            _ExplainCard(summary: summary, threshold: threshold),

            // Attendance history heading
            Row(
              children: [
                Text('History', style: theme.textTheme.titleLarge),
                const Spacer(),
                Text(
                  '${history.length} ${history.length == 1 ? 'entry' : 'entries'}',
                  style: theme.textTheme.labelMedium,
                ),
              ],
            ),

            // Empty history state or records
            if (history.isEmpty)
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  children: [
                    Icon(
                      Icons.event_note_outlined,
                      size: 36,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Nothing recorded yet',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Record each class as you go and your attendance builds up here.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              )
            else
              Column(
                children: [
                  for (final r in history)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _RecordTile(
                        record: r,
                        onEdit: () => context.push(
                          '/student/attendance/entry/${r.id}/edit',
                        ),
                        onDelete: () => _delete(context, ref, r),
                      ),
                    ),
                ],
              ),
          ],
          startMs: 40,
          stepMs: 70,
          gap: AppSpacing.md - 2,
        ),
      ),
    );
  }
}

class _ExplainCard extends StatelessWidget {
  const _ExplainCard({required this.summary, required this.threshold});

  final AttendanceSummary summary;
  final int threshold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final level = summary.level;
    final color = levelColor(context, level);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Where you stand',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              LevelBadge(level: level),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            summary.message,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (summary.hasData) ...[
            const SizedBox(height: 10),
            Text(
              '${summary.attended} ÷ ${summary.eligible} = ${formatPercent(summary.percentage)}. Cancelled classes are excluded.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              'The number of classes you can still miss assumes every future missed class counts as an eligible class, with no other changes.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({
    required this.record,
    required this.onEdit,
    required this.onDelete,
  });

  final AttendanceRecord record;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final (level, icon) = switch (record.status) {
      AttendanceStatus.attended => (
        AttendanceLevel.safe,
        Icons.check_circle_outline,
      ),
      AttendanceStatus.missed => (
        AttendanceLevel.critical,
        Icons.cancel_outlined,
      ),
      AttendanceStatus.cancelled => (
        AttendanceLevel.noData,
        Icons.remove_circle_outline,
      ),
    };

    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
      onTap: onEdit,
      child: Row(
        children: [
          Container(
            width: 48,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(
                  monthShort(record.date).toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.primary,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  '${record.date.day}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.primary,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 18, color: levelColor(context, level)),
                    const SizedBox(width: 6),
                    Text(
                      record.status.label,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: levelColor(context, level),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  record.note.isEmpty
                      ? formatShortDate(record.date)
                      : '${formatShortDate(record.date)} · ${record.note}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'More actions',
            onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ],
      ),
    );
  }
}
