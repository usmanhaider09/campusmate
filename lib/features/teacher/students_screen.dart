import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/enrollment.dart';
import '../../data/models/master_course.dart';
import '../../data/repositories/enrollment_repository.dart';
import 'class_summary.dart';
import 'teacher_providers.dart';

/// The join code and the enrolled students of one course.
class StudentsScreen extends ConsumerStatefulWidget {
  const StudentsScreen({super.key, required this.courseId});

  final String courseId;

  @override
  ConsumerState<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends ConsumerState<StudentsScreen> {
  bool _generating = false;

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _generate(MasterCourse course, {required bool replacing}) async {
    if (replacing) {
      final ok = await showConfirmDialog(
        context,
        title: 'Create a new code?',
        message: 'The old code will stop working. Students who already joined stay in the course.',
        confirmLabel: 'Create new code',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _generating = true);
    try {
      await ref.read(enrollmentRepositoryProvider).generateJoinCode(course);
    } on AppException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _remove(Enrollment student) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Remove ${student.studentName}?',
      message: 'They will no longer see this course. They can join again with the code.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref
          .read(enrollmentRepositoryProvider)
          .removeStudent(widget.courseId, student.studentUid);
    } on AppException catch (e) {
      _snack(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final course = courseById(
      ref.watch(myCoursesProvider).value,
      widget.courseId,
    );
    final code = ref.watch(joinCodeProvider(widget.courseId));
    final students = ref.watch(enrollmentsProvider(widget.courseId));
    final summaries = ref.watch(classSummaryProvider(widget.courseId));

    return Scaffold(
      appBar: AppBar(title: const Text('Students')),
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
              tint: AppTints.mint,
              builder: (context, style) {
                final current = code.value;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'JOIN CODE',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: style.muted,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (code.hasError)
                      Text(
                        "Couldn't load the code. Publish the latest firestore.rules.",
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: style.muted,
                        ),
                      )
                    else if (current == null) ...[
                      Text(
                        code.isLoading ? ' ' : 'Create a code and share it with your students. They enter it in the app to join this course.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: style.muted,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppButton(
                        label: 'Create join code',
                        icon: Icons.key_outlined,
                        isLoading: _generating,
                        onPressed: course == null
                            ? null
                            : () => _generate(course, replacing: false),
                      ),
                    ] else ...[
                      Semantics(
                        label: 'Join code $current',
                        child: Text(
                          current,
                          style: theme.textTheme.displaySmall?.copyWith(
                            color: style.strong,
                            letterSpacing: 6,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              label: 'Copy',
                              icon: Icons.copy_outlined,
                              variant: AppButtonVariant.secondary,
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: current),
                                );
                                _snack('Code copied');
                              },
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md - 4),
                          Expanded(
                            child: AppButton(
                              label: 'New code',
                              icon: Icons.refresh,
                              variant: AppButtonVariant.secondary,
                              isLoading: _generating,
                              onPressed: course == null
                                  ? null
                                  : () => _generate(course, replacing: true),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          students.when(
            loading: () => const Padding(
              padding: EdgeInsets.only(top: 40),
              child: LoadingIndicator(),
            ),
            error: (error, stack) => const EmptyState(
              icon: Icons.cloud_off_outlined,
              title: "Couldn't load students",
              message: 'Check your connection, and that the latest firestore.rules are published.',
            ),
            data: (list) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  list.length == 1 ? '1 student' : '${list.length} students',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.md - 4),
                if (list.isEmpty)
                  const EmptyState(
                    icon: Icons.groups_outlined,
                    title: 'No students yet',
                    message: 'Share the join code. Students appear here as soon as they join.',
                  )
                else
                  for (var i = 0; i < list.length; i++) ...[
                    Reveal(
                      key: ValueKey(list[i].studentUid),
                      delay: Duration(milliseconds: (i < 8 ? i : 8) * 40),
                      child: _StudentCard(
                        student: list[i],
                        summary: summaries[list[i].studentUid],
                        onRemove: () => _remove(list[i]),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md - 4),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StudentCard extends StatelessWidget {
  const _StudentCard({
    required this.student,
    required this.onRemove,
    this.summary,
  });

  final Enrollment student;
  final StudentSummary? summary;
  final VoidCallback onRemove;

  /// Below this attendance percentage the badge turns yellow, and red under 50.
  static const _lowAttendance = 75;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = AppTints.lavender;
    final name = student.studentName.trim();

    final s = summary;
    final percent = s?.percent;
    final grade = s?.grade;
    final hasGrade = grade != null && grade.summary.isNotEmpty;

    return AppCard(
      child: Row(
        children: [
          Container(
            height: 44,
            width: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tint.background(context),
              shape: BoxShape.circle,
            ),
            child: Text(
              name.isEmpty ? '?' : name[0].toUpperCase(),
              style: theme.textTheme.titleMedium?.copyWith(
                color: tint.ink(context),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? 'Unnamed student' : name,
                  style: theme.textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (student.studentNumber.isNotEmpty)
                  Text(
                    student.studentNumber,
                    style: theme.textTheme.labelLarge,
                  ),
                Text(
                  student.studentEmail,
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (percent != null || hasGrade) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (percent != null)
                        StatusBadge(
                          label: 'Attendance $percent%',
                          tone: percent >= _lowAttendance
                              ? BadgeTone.success
                              : (percent >= 50
                                    ? BadgeTone.warning
                                    : BadgeTone.danger),
                          icon: Icons.fact_check_outlined,
                        ),
                      if (hasGrade)
                        StatusBadge(
                          label: 'Grade ${grade.summary}',
                          tone: BadgeTone.info,
                          icon: Icons.grade_outlined,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove ${student.studentName}',
            icon: const Icon(Icons.person_remove_outlined),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
