import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/assessment.dart';
import '../../../data/models/course_content.dart';
import '../../../data/models/master_course.dart';
import '../../../data/repositories/course_records_repository.dart';
import '../../../data/repositories/enrollment_repository.dart';
import '../../auth/auth_controller.dart';
import '../../shared/assessment_providers.dart';
import '../../teacher/teacher_providers.dart';
import 'official_record_sections.dart';
import 'quiz_section.dart';
import 'course_total_section.dart';
import 'university_providers.dart';

/// A joined university course: its attendance, grade, assignments and
/// announcements.
class UniversityCourseDetailScreen extends ConsumerWidget {
  const UniversityCourseDetailScreen({super.key, required this.courseId});

  final String courseId;

  Future<void> _leave(
    BuildContext context,
    WidgetRef ref,
    MasterCourse course,
  ) async {
    final uid = ref.read(authControllerProvider).user?.uid;
    if (uid == null) return;
    final ok = await showConfirmDialog(
      context,
      title: 'Leave ${course.code.toUpperCase()}?',
      message: 'You will stop seeing its announcements and assignments. You can join again with the code.',
      confirmLabel: 'Leave course',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(enrollmentRepositoryProvider).leave(courseId, uid);
      if (context.mounted) context.pop();
    } on AppException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final courses = ref.watch(universityCoursesProvider);
    final ids = ref.watch(myCourseIdsProvider);

    final course = _find(courses.value, courseId);
    final enrolled = ids.value?.contains(courseId) ?? false;

    if (course == null || !enrolled) {
      return Scaffold(
        appBar: AppBar(),
        body: (courses.isLoading || ids.isLoading)
            ? const LoadingIndicator()
            : EmptyState(
                icon: Icons.search_off,
                title: 'Course not available',
                message: 'You may have left it, or the teacher removed you.',
                actionLabel: 'Go back',
                onAction: () => context.pop(),
              ),
      );
    }

    final posts = ref.watch(announcementsProvider(courseId));
    final work = ref.watch(courseAssignmentsProvider(courseId));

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
                  if (course.teacherName.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      course.teacherName,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: style.muted,
                      ),
                    ),
                  ],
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
          const SizedBox(height: AppSpacing.lg - 4),
          OfficialAttendanceSection(courseId: courseId),
          const SizedBox(height: AppSpacing.md),
          OfficialGradeSection(courseId: courseId),
          const SizedBox(height: AppSpacing.md),
          CourseTotalSection(courseId: courseId),
          const SizedBox(height: AppSpacing.md),
          const SectionHeader(title: 'Assignments'),
          work.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: LoadingIndicator(),
            ),
            error: (error, stack) => const _Note(
              'Could not load assignments. Publish the latest firestore.rules.',
            ),
            data: (list) => list.isEmpty
                ? const _Note('No assignments from your teacher yet.')
                : Column(
                    children: [
                      for (final a in list) ...[
                        _AssignmentTile(item: a, courseId: courseId),
                        const SizedBox(height: AppSpacing.md - 4),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: AppSpacing.md),
          QuizSection(courseId: courseId),
          const SizedBox(height: AppSpacing.md),
          const SectionHeader(title: 'Announcements'),
          posts.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: LoadingIndicator(),
            ),
            error: (error, stack) => const _Note(
              'Could not load announcements. Publish the latest firestore.rules.',
            ),
            data: (list) => list.isEmpty
                ? const _Note('No announcements yet.')
                : Column(
                    children: [
                      for (final p in list) ...[
                        _PostTile(post: p),
                        const SizedBox(height: AppSpacing.md - 4),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: 'Leave course',
            icon: Icons.logout,
            variant: AppButtonVariant.secondary,
            onPressed: () => _leave(context, ref, course),
          ),
        ],
      ),
    );
  }
}

MasterCourse? _find(List<MasterCourse>? list, String id) {
  if (list == null) return null;
  for (final c in list) {
    if (c.id == id) return c;
  }
  return null;
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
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

class _AssignmentTile extends ConsumerWidget {
  const _AssignmentTile({required this.item, required this.courseId});

  final CourseAssignment item;
  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final tint = AppTints.lavender;
    final now = DateTime.now();

    final sub = ref
        .watch(
          mySubmissionProvider((courseId: courseId, assignmentId: item.id)),
        )
        .value;
    final status = submissionStatus(sub, item.dueAt, now);

    final StatusBadge badge;
    switch (status) {
      case SubmissionStatus.graded:
        final total = item.maxMarks;
        badge = StatusBadge(
          label:
              'Marked · ${formatMarks(sub!.marks!)}${total != null ? '/${formatMarks(total)}' : ''}',
          tone: BadgeTone.success,
          icon: Icons.check_circle_outline,
        );
      case SubmissionStatus.submitted:
        badge = const StatusBadge(
          label: 'Handed in',
          tone: BadgeTone.success,
          icon: Icons.task_alt,
        );
      case SubmissionStatus.late:
        badge = const StatusBadge(
          label: 'Handed in late',
          tone: BadgeTone.warning,
          icon: Icons.schedule,
        );
      case SubmissionStatus.missing:
        badge = const StatusBadge(
          label: 'Not handed in',
          tone: BadgeTone.danger,
          icon: Icons.error_outline,
        );
      case SubmissionStatus.pending:
        badge = item.dueAt.difference(now).inHours <= 48
            ? const StatusBadge(
                label: 'Due soon',
                tone: BadgeTone.warning,
                icon: Icons.schedule,
              )
            : const StatusBadge(
                label: 'Upcoming',
                tone: BadgeTone.info,
                icon: Icons.event_outlined,
              );
    }

    return AppCard(
      onTap: () => context.push(
        '/student/more/university/$courseId/assignment/${item.id}',
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              color: tint.background(context),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.assignment_outlined, color: tint.ink(context)),
          ),
          const SizedBox(width: AppSpacing.md - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  'Due ${formatShortDate(item.dueAt)} · ${formatTime(item.dueAt)}',
                  style: theme.textTheme.bodySmall,
                ),
                if (item.description.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    item.description,
                    style: theme.textTheme.bodyMedium,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    badge,
                    if (item.hasAttachment)
                      const StatusBadge(
                        label: 'File attached',
                        icon: Icons.attach_file,
                      ),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
        ],
      ),
    );
  }
}

class _PostTile extends StatelessWidget {
  const _PostTile({required this.post});

  final Announcement post;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = AppTints.butter;
    final created = post.createdAt;

    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              color: tint.background(context),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.campaign_outlined, color: tint.ink(context)),
          ),
          const SizedBox(width: AppSpacing.md - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(post.title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  [
                    if (post.authorName.isNotEmpty) post.authorName,
                    if (created != null)
                      '${formatShortDate(created)} · ${formatTime(created)}',
                  ].join(' · '),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(post.body, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
