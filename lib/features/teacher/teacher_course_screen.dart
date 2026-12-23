import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import 'teacher_providers.dart';

/// One course, from the teacher's point of view.
class TeacherCourseScreen extends ConsumerWidget {
  const TeacherCourseScreen({super.key, required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final courses = ref.watch(myCoursesProvider);
    final course = courseById(courses.value, courseId);

    if (course == null) {
      return Scaffold(
        appBar: AppBar(),
        body: courses.isLoading
            ? const LoadingIndicator()
            : EmptyState(
                icon: Icons.search_off,
                title: 'Course not found',
                message: 'It may have been reassigned to someone else.',
                actionLabel: 'Go back',
                onAction: () => context.pop(),
              ),
      );
    }

    final announcements = ref.watch(announcementsProvider(courseId)).value;
    final assignments = ref.watch(courseAssignmentsProvider(courseId)).value;
    final students = ref.watch(enrollmentsProvider(courseId)).value;

    return Scaffold(
      appBar: AppBar(title: Text(course.code.toUpperCase())),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md + 4,
          AppSpacing.md,
          AppSpacing.md + 4,
          AppSpacing.lg,
        ),
        children: [
          Reveal(
            child: HeroCard(
              tint: AppTints.sky,
              builder: (context, style) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.name,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: style.strong,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '${course.semester} · ${course.creditHours} credit hours',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: style.muted,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md - 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _Pill(
                        icon: Icons.schedule,
                        text: course.scheduleLabel,
                        style: style,
                      ),
                      if (course.room.isNotEmpty)
                        _Pill(
                          icon: Icons.meeting_room_outlined,
                          text: course.room,
                          style: style,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Manage this course', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md - 4),

          Reveal(
            delay: const Duration(milliseconds: 80),
            child: _HubTile(
              icon: Icons.campaign_outlined,
              tint: AppTints.butter,
              title: 'Announcements',
              subtitle: announcements == null
                  ? 'Share news with this course'
                  : '${announcements.length} posted',
              onTap: () =>
                  context.push('/teacher/courses/$courseId/announcements'),
            ),
          ),
          const SizedBox(height: AppSpacing.md - 4),

          Reveal(
            delay: const Duration(milliseconds: 140),
            child: _HubTile(
              icon: Icons.assignment_outlined,
              tint: AppTints.lavender,
              title: 'Assignments',
              subtitle: assignments == null
                  ? 'Publish work for this course'
                  : '${assignments.length} published',
              onTap: () =>
                  context.push('/teacher/courses/$courseId/assignments'),
            ),
          ),
          const SizedBox(height: AppSpacing.md - 4),

          Reveal(
            delay: const Duration(milliseconds: 200),
            child: _HubTile(
              icon: Icons.groups_outlined,
              tint: AppTints.mint,
              title: 'Students',
              subtitle: students == null
                  ? 'Join code and enrolled students'
                  : (students.length == 1
                        ? '1 student joined'
                        : '${students.length} students joined'),
              onTap: () => context.push('/teacher/courses/$courseId/students'),
            ),
          ),

          // Attendance tile
          const SizedBox(height: AppSpacing.md - 4),
          Reveal(
            delay: const Duration(milliseconds: 260),
            child: _HubTile(
              icon: Icons.fact_check_outlined,
              tint: AppTints.mint,
              title: 'Attendance',
              subtitle: 'Mark official attendance by date',
              onTap: () =>
                  context.push('/teacher/courses/$courseId/attendance'),
            ),
          ),

          // Grades tile
          const SizedBox(height: AppSpacing.md - 4),
          Reveal(
            delay: const Duration(milliseconds: 320),
            child: _HubTile(
              icon: Icons.grade_outlined,
              tint: AppTints.butter,
              title: 'Grades',
              subtitle: 'Enter marks and grades for each student',
              onTap: () => context.push('/teacher/courses/$courseId/grades'),
            ),
          ),

          // Quizzes tile
          const SizedBox(height: AppSpacing.md - 4),
          Reveal(
            delay: const Duration(milliseconds: 380),
            child: _HubTile(
              icon: Icons.quiz_outlined,
              tint: AppTints.sky,
              title: 'Quizzes',
              subtitle: "Create quizzes and enter every student's marks",
              onTap: () => context.push('/teacher/courses/$courseId/quizzes'),
            ),
          ),

          // Papers tile (NEW)
          const SizedBox(height: AppSpacing.md - 4),
          Reveal(
            delay: const Duration(milliseconds: 410),
            child: _HubTile(
              icon: Icons.description_outlined,
              tint: AppTints.butter,
              title: 'Papers',
              subtitle: 'Midterm paper and final paper: total marks and every student\'s marks',
              onTap: () => context.push('/teacher/courses/$courseId/papers'),
            ),
          ),

          // Course total tile
          const SizedBox(height: AppSpacing.md - 4),
          Reveal(
            delay: const Duration(milliseconds: 440),
            child: _HubTile(
              icon: Icons.calculate_outlined,
              tint: AppTints.lavender,
              title: 'Course total',
              subtitle: "Set the weights, see each student's total, publish final grades",
              onTap: () => context.push('/teacher/courses/$courseId/total'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text, required this.style});

  final IconData icon;
  final String text;
  final HeroStyle style;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: style.chip,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: style.strong),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: style.strong, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _HubTile extends StatelessWidget {
  const _HubTile({
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final AppTint tint;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: tint.background(context),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(icon, color: tint.ink(context)),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          if (onTap != null)
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant)
          else
            const StatusBadge(
              label: 'Coming soon',
              tone: BadgeTone.neutral,
              icon: Icons.schedule,
            ),
        ],
      ),
    );
  }
}
