import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/hero_colors.dart';
import '../../../core/utils/color_utils.dart';
import '../../../core/utils/format_utils.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/course.dart';
import '../../../data/repositories/course_repository.dart';
import '../../auth/auth_controller.dart';
import 'course_providers.dart';
import '../attendance/attendance_sections.dart';
import '../../../data/models/assignment.dart';
import '../../../services/notifications/notification_service.dart';
import '../assignments/assignment_providers.dart';
import '../assignments/course_assignments_section.dart';

class CourseDetailScreen extends ConsumerStatefulWidget {
  const CourseDetailScreen({super.key, required this.courseId});

  final String courseId;

  @override
  ConsumerState<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends ConsumerState<CourseDetailScreen> {
  bool _deleting = false;

  Future<void> _delete(Course course) async {
    final uid = ref.read(authControllerProvider).user?.uid;
    if (uid == null) return;

    final ok = await showConfirmDialog(
      context,
      title: 'Delete ${course.code.toUpperCase()}?',
      message: "This permanently deletes the course and its class schedule. Assignments and attendance records linked to it will be deleted too. This can't be undone.",
      confirmLabel: 'Delete course',
      destructive: true,
    );

    if (!ok || !mounted) return;

    setState(() => _deleting = true);

    try {
      final linked =
          ref.read(assignmentsProvider).value ?? const <Assignment>[];

      for (final x in linked.where((x) => x.courseId == course.id)) {
        await NotificationService.instance.cancel(x.notificationId);
      }

      await ref.read(courseRepositoryProvider).delete(uid, course.id);

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Course deleted')));

      context.pop();
    } on AppException catch (e) {
      if (!mounted) return;

      setState(() => _deleting = false);

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ref
        .watch(coursesProvider)
        .when(
          loading: () =>
              Scaffold(appBar: AppBar(), body: const LoadingIndicator()),
          error: (error, stack) => Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.cloud_off_outlined,
              title: "Couldn't load this course",
              message: 'Check your connection and try again.',
            ),
          ),
          data: (list) {
            final matches = list.where((c) => c.id == widget.courseId);

            if (matches.isEmpty) {
              if (_deleting) {
                return const Scaffold(body: SizedBox.shrink());
              }

              return Scaffold(
                appBar: AppBar(),
                body: EmptyState(
                  icon: Icons.search_off,
                  title: 'Course not found',
                  message: 'It may have been deleted.',
                  actionLabel: 'Back to courses',
                  onAction: () => context.pop(),
                ),
              );
            }

            return _buildDetail(context, matches.first);
          },
        );
  }

  Widget _buildDetail(BuildContext context, Course course) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final heroColor = shade(course.color, 0.26);
    final hero = HeroColors.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Course details'),
        actions: [
          IconButton(
            tooltip: 'Edit course',
            icon: const Icon(Icons.edit_outlined),
            onPressed: _deleting
                ? null
                : () => context.push('/student/courses/${course.id}/edit'),
          ),
          IconButton(
            tooltip: 'Delete course',
            icon: const Icon(Icons.delete_outline),
            onPressed: _deleting ? null : () => _delete(course),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: staggered(
          [
            // Course header card
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: hero.background,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: course.color, width: 2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: hero.soft,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          course.code.toUpperCase(),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: hero.ink,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        course.isSelfStudy
                            ? 'Self-study'
                            : plural(course.creditHours, 'credit'),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: hero.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    course.name,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: hero.ink,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Icon(Icons.person_outline, size: 18, color: hero.muted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          course.teacher.isEmpty
                              ? 'Teacher not added'
                              : course.teacher,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: hero.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Course information
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md + 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Course info', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.md),
                  _InfoRow(
                    icon: Icons.calendar_month_outlined,
                    label: 'Semester',
                    value: course.semester,
                  ),
                  const SizedBox(height: AppSpacing.md - 4),
                  if (!course.isSelfStudy) ...[
                    _InfoRow(
                      icon: Icons.stars_outlined,
                      label: 'Credit hours',
                      value: '${course.creditHours}',
                    ),
                    const SizedBox(height: AppSpacing.md - 4),
                  ],
                  _InfoRow(
                    icon: Icons.meeting_room_outlined,
                    label: 'Room',
                    value: course.room.isEmpty ? 'Not set' : course.room,
                  ),
                ],
              ),
            ),

            // Weekly schedule
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md + 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Weekly schedule', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.md),
                  if (course.hasSchedule) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (var i = 0; i < 7; i++)
                          _DayDot(
                            letter: Course.dayShort[i][0],
                            semanticLabel: Course.dayLong[i],
                            active: course.days.contains(i + 1),
                            color: heroColor,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          course.timeLabel,
                          style: theme.textTheme.titleSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Change days or time',
                      icon: Icons.edit_calendar_outlined,
                      variant: AppButtonVariant.secondary,
                      expand: false,
                      onPressed: _deleting
                          ? null
                          : () => context.push(
                              '/student/courses/${course.id}/edit',
                            ),
                    ),
                  ] else ...[
                    Text(
                      'No class times yet. Add them to see this course in your timetable.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Add schedule',
                      icon: Icons.add,
                      variant: AppButtonVariant.secondary,
                      expand: false,
                      onPressed: () =>
                          context.push('/student/courses/${course.id}/edit'),
                    ),
                  ],
                ],
              ),
            ),

            // Attendance section
            CourseAttendanceCard(courseId: course.id),

            // Assignments section
            CourseAssignmentsSection(courseId: course.id),

            // Edit course button
            AppButton(
              label: 'Edit course',
              icon: Icons.edit_outlined,
              onPressed: _deleting
                  ? null
                  : () => context.push('/student/courses/${course.id}/edit'),
            ),
          ],
          startMs: 50,
          gap: AppSpacing.md,
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 12),
        Text(label, style: theme.textTheme.bodyMedium),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.titleSmall,
          ),
        ),
      ],
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({
    required this.letter,
    required this.semanticLabel,
    required this.active,
    required this.color,
  });

  final String letter;
  final String semanticLabel;
  final bool active;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Semantics(
      label: active ? '$semanticLabel, class day' : semanticLabel,
      excludeSemantics: true,
      child: Container(
        height: 38,
        width: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: active ? color : Colors.transparent,
          border: Border.all(color: active ? color : scheme.outline),
        ),
        child: Text(
          letter,
          style: theme.textTheme.labelLarge?.copyWith(
            color: active ? Colors.white : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
