import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/course_total.dart';
import '../../core/widgets/widgets.dart';
import '../../data/repositories/course_records_repository.dart';
import '../../data/repositories/grading_repository.dart';
import '../auth/auth_controller.dart';
import '../shared/course_total_breakdown.dart';
import '../shared/grading_providers.dart';

/// Every student's total in one course, worked out from the weights, and a
/// button to publish those totals as the students' final grades.
class CourseTotalsScreen extends ConsumerStatefulWidget {
  const CourseTotalsScreen({super.key, required this.courseId});

  final String courseId;

  @override
  ConsumerState<CourseTotalsScreen> createState() => _CourseTotalsScreenState();
}

class _CourseTotalsScreenState extends ConsumerState<CourseTotalsScreen> {
  bool _publishing = false;

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _publish(ClassTotals data) async {
    final user = ref.read(authControllerProvider).user;
    if (user == null) return;

    final entries = <({String uid, String name, double marks})>[
      for (final s in data.students)
        if (s.total.percent != null)
          (
            uid: s.uid,
            name: s.name,
            marks: double.parse(s.total.percent!.toStringAsFixed(2)),
          ),
    ];

    if (entries.isEmpty) {
      _snack('No student has any marks yet.');
      return;
    }

    final partial = data.students.any((s) => !s.total.isComplete);
    final ok = await showConfirmDialog(
      context,
      title: 'Publish as final grades?',
      message:
          "Each student's total (out of 100) becomes their official final result, and appears in their GPA calculator. This replaces any marks or grade you entered before for ${entries.length} ${entries.length == 1 ? 'student' : 'students'}."
          '${partial ? '\n\nSome totals are still based on only part of the marks.' : ''}',
      confirmLabel: 'Publish',
    );
    if (!ok || !mounted) return;

    setState(() => _publishing = true);
    try {
      await ref
          .read(gradingRepositoryProvider)
          .publishFinalGrades(
            courseId: widget.courseId,
            entries: entries,
            gradedBy: user.uid,
          );
      _snack('Final grades published for ${entries.length} students');
    } on AppException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weightsAsync = ref.watch(gradingWeightsProvider(widget.courseId));
    final data = ref.watch(classTotalsProvider(widget.courseId));

    if (weightsAsync.hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Course total')),
        body: const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load the course total",
          message: 'Check your connection, and that the latest firestore.rules are published.',
        ),
      );
    }

    if (data == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Course total')),
        body: const LoadingIndicator(),
      );
    }

    final weights = data.weights;
    if (!weights.isSet) {
      return Scaffold(
        appBar: AppBar(title: const Text('Course total')),
        body: EmptyState(
          icon: Icons.calculate_outlined,
          title: 'Set up the course total',
          message: 'Choose how much assignments, quizzes, exams and attendance count. Then every student gets a total.',
          actionLabel: 'Set the weights',
          onAction: () =>
              context.push('/teacher/courses/${widget.courseId}/total/weights'),
        ),
      );
    }

    final withTotal = data.students
        .where((s) => s.total.percent != null)
        .toList();

    final average = withTotal.isEmpty
        ? null
        : withTotal.fold(0.0, (s, e) => s + e.total.percent!) /
              withTotal.length;

    return Scaffold(
      appBar: AppBar(title: const Text('Course total')),
      bottomNavigationBar: data.students.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.md - 4,
                ),
                child: AppButton(
                  label: 'Publish as final grades',
                  icon: Icons.publish,
                  isLoading: _publishing,
                  onPressed: withTotal.isEmpty ? null : () => _publish(data),
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          for (final a in data.needsTotalMarks) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: theme.colorScheme.error,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          '"${a.title}" has marks but no total marks, so it is not counted yet. Add its total marks.',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton(
                    label: 'Add total marks',
                    icon: Icons.edit_outlined,
                    variant: AppButtonVariant.secondary,
                    onPressed: () => context.push(
                      '/teacher/courses/${widget.courseId}/assignments/${a.id}/edit',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md - 4),
          ],
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Weights', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in TotalPart.values)
                      if (weightOf(weights, p) > 0)
                        StatusBadge(
                          label:
                              '${totalPartLabel(p)} ${formatMarks(weightOf(weights, p))}%',
                          tone: BadgeTone.info,
                        ),
                  ],
                ),
                if (average != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Class average so far: ${average.toStringAsFixed(1)}%',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Edit weights',
                  icon: Icons.tune,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => context.push(
                    '/teacher/courses/${widget.courseId}/total/weights',
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'All assignments of the semester together count as one part, all quizzes as another, and so on. Only work that already has marks is counted, so a total is "so far" until every part has marks. Tap a student to see exactly what is counted.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (data.students.isEmpty)
            const EmptyState(
              icon: Icons.groups_outlined,
              title: 'No students yet',
              message: 'Students appear here once they join this course.',
            )
          else
            for (final s in data.students) ...[
              _StudentTotalCard(student: s),
              const SizedBox(height: AppSpacing.md - 4),
            ],
        ],
      ),
    );
  }
}

class _StudentTotalCard extends StatelessWidget {
  const _StudentTotalCard({required this.student});

  final StudentTotal student;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = student.total;
    final percent = total.percent;
    final name = student.name.trim();

    return AppCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 4,
          ),
          title: Text(
            name.isEmpty ? 'Unnamed student' : name,
            style: theme.textTheme.titleSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: student.number.isEmpty
              ? null
              : Text(student.number, style: theme.textTheme.bodySmall),
          trailing: percent == null
              ? const StatusBadge(label: 'No marks')
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${total.pointsSoFar.toStringAsFixed(1)} / ${formatMarks(total.totalWeight)}',
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      total.isComplete ? 'final' : 'so far',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
          childrenPadding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [CourseTotalBreakdown(total: total)],
        ),
      ),
    );
  }
}
