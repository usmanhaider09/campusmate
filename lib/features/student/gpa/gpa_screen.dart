import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/hero_colors.dart';
import '../../../core/utils/gpa_calculator.dart';
import '../../../core/utils/grading_scales.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/course.dart';
import '../../../data/models/grade_record.dart';
import '../../../data/repositories/grade_repository.dart';
import '../../auth/auth_controller.dart';
import '../courses/course_providers.dart';
import '../courses/semester_sheet.dart';
import 'gpa_providers.dart';
import 'gpa_sheets.dart';

const _newGradePath = '/student/more/gpa/new';
const _newSemesterPath = '/student/more/gpa/previous/new';

String _editSemesterPath(String id) => '/student/more/gpa/previous/$id/edit';

void _officialNote(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      const SnackBar(
        content: Text(
          'This grade comes from your university course. It updates by itself when your teacher changes the marks.',
        ),
      ),
    );
}

class GpaScreen extends ConsumerWidget {
  const GpaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gradesAsync = ref.watch(gradesProvider);
    final coursesAsync = ref.watch(coursesProvider);

    Widget body;
    if (gradesAsync.hasError || coursesAsync.hasError) {
      body = EmptyState(
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load your grades",
        message: 'Check your connection, and that the latest firestore.rules are published.',
        actionLabel: 'Try again',
        onAction: () {
          ref.invalidate(gradesProvider);
          ref.invalidate(coursesProvider);
        },
      );
    } else {
      final grades = gradesAsync.value;
      final courses = coursesAsync.value;
      body = (grades == null || courses == null)
          ? const LoadingIndicator(message: 'Loading your grades…')
          : _GpaBody(grades: grades, courses: courses);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('GPA calculator')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(_newGradePath),
        icon: const Icon(Icons.add),
        label: const Text('Add grade'),
      ),
      body: body,
    );
  }
}

class _GpaBody extends ConsumerWidget {
  const _GpaBody({required this.grades, required this.courses});

  final List<GradeRecord> grades;
  final List<Course> courses;

  Future<void> _importCourses(
    BuildContext context,
    WidgetRef ref,
    List<Course> missing,
    String semester,
  ) async {
    final uid = ref.read(authControllerProvider).user?.uid;
    if (uid == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(gradeRepositoryProvider).addMany(uid, [
        for (final c in missing)
          GradeRecord(
            id: '',
            courseName: c.name,
            courseCode: c.code,
            courseId: c.id,
            creditHours: c.creditHours,
            semester: semester,
          ),
      ]);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Added ${missing.length} ${missing.length == 1 ? 'course' : 'courses'}. Now add their grades.',
          ),
        ),
      );
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _quickGrade(
    BuildContext context,
    WidgetRef ref,
    GradeRecord record,
    GradingScale scale,
  ) async {
    if (record.isOfficial) {
      _officialNote(context);
      return;
    }

    // A number-only scale (percentage, out of 20, custom) has no letters to
    // pick from, so open the full form where the number is typed.
    if (record.isSummary) {
      context.push(_editSemesterPath(record.id));
      return;
    }
    if (!scale.hasLetters) {
      context.push('/student/more/gpa/${record.id}/edit');
      return;
    }
    final pick = await showGradeSheet(
      context,
      scale: scale,
      currentLabel: record.gradeLabel,
      title: record.courseCode.isEmpty
          ? record.courseName
          : record.courseCode.toUpperCase(),
    );
    if (pick == null) return;
    final uid = ref.read(authControllerProvider).user?.uid;
    if (uid == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(gradeRepositoryProvider)
          .save(uid, record.withGrade(pick.label));
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final semester = ref.watch(selectedSemesterProvider);
    final scale = ref.watch(gradingScaleProvider);

    final inSemester = grades.where((g) => g.semester == semester).toList()
      ..sort(
        (a, b) =>
            a.courseName.toLowerCase().compareTo(b.courseName.toLowerCase()),
      );
    final semResult = calculateGpa(inSemester, scale);
    final cumResult = calculateGpa(grades, scale);
    final breakdown = semesterBreakdown(grades, scale);

    final linkedIds = {
      for (final g in grades)
        if (g.courseId != null) g.courseId!,
    };
    // Self-study courses are never graded or counted in GPA.
    final missing = courses
        .where(
          (c) =>
              c.countsForGpa &&
              c.semester == semester &&
              !linkedIds.contains(c.id),
        )
        .toList();

    final counts = <String, int>{};
    for (final g in grades) {
      counts[g.semester] = (counts[g.semester] ?? 0) + 1;
    }
    final summaries = <String, GradeRecord>{
      for (final g in grades)
        if (g.isSummary) g.semester: g,
    };

    Future<void> pickSemester() async {
      final picked = await showSemesterSheet(
        context,
        selected: semester,
        counts: counts,
      );
      if (picked != null) {
        ref.read(selectedSemesterProvider.notifier).select(picked);
      }
    }

    if (grades.isEmpty && missing.isEmpty) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: _SemesterButton(
              label: semester,
              summary: 'No grades yet',
              onTap: pickSemester,
            ),
          ),
          Expanded(
            child: EmptyState(
              icon: Icons.calculate_outlined,
              title: 'Estimate your GPA',
              message: 'Add the grades you have received, or the ones you expect, and your semester GPA and CGPA appear here. Already finished some semesters? Add their results too.',
              actionLabel: 'Add a grade',
              onAction: () => context.push(_newGradePath),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              96,
            ),
            child: AppButton(
              label: 'Add a previous semester',
              icon: Icons.history,
              variant: AppButtonVariant.secondary,
              onPressed: () => context.push(_newSemesterPath),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        110,
      ),
      children: staggered(
        [
          _SemesterButton(
            label: semester,
            summary: inSemester.isEmpty
                ? 'No grades yet'
                : '${inSemester.length} ${inSemester.length == 1 ? 'course' : 'courses'}',
            onTap: pickSemester,
          ),
          _ScoreCard(
            semester: semResult,
            cumulative: cumResult,
            scale: scale,
            onScaleTap: () => showScaleSheet(context),
          ),
          _SemestersCard(
            breakdown: breakdown,
            counts: counts,
            summaries: summaries,
            selected: semester,
            cumulative: cumResult,
            scale: scale,
            onSelect: (s) =>
                ref.read(selectedSemesterProvider.notifier).select(s),
            onEditResult: (r) => context.push(_editSemesterPath(r.id)),
            onAdd: () => context.push(_newSemesterPath),
          ),
          if (missing.isNotEmpty)
            _ImportBanner(
              count: missing.length,
              semester: semester,
              onAdd: () => _importCourses(context, ref, missing, semester),
            ),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Courses in $semester',
                  style: theme.textTheme.titleLarge,
                ),
              ),
            ],
          ),
          if (inSemester.isEmpty)
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: [
                  Icon(
                    Icons.grading_outlined,
                    size: 36,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'No grades for $semester',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Add a grade to include this semester in your GPA.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            )
          else
            Column(
              children: [
                for (final r in inSemester)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _GradeTile(
                      record: r,
                      scale: scale,
                      onTap: () => r.isOfficial
                          ? _officialNote(context)
                          : context.push(
                              r.isSummary
                                  ? _editSemesterPath(r.id)
                                  : '/student/more/gpa/${r.id}/edit',
                            ),
                      onGradeTap: () => _quickGrade(context, ref, r, scale),
                    ),
                  ),
              ],
            ),
          if (semResult.ungraded.isNotEmpty)
            _NoticeCard(
              text:
                  '${semResult.ungraded.length} ${semResult.ungraded.length == 1 ? 'course has' : 'courses have'} no usable grade yet and ${semResult.ungraded.length == 1 ? 'is' : 'are'} not counted. A missing grade is never treated as zero.',
            ),
          _ExplainCard(
            semesterLabel: semester,
            semester: semResult,
            cumulative: cumResult,
            breakdown: breakdown,
            scale: scale,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              "These numbers are planning estimates. They are not your official transcript, and your university's grading rules may differ.",
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
        startMs: 40,
        stepMs: 60,
        gap: AppSpacing.md,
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

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({
    required this.semester,
    required this.cumulative,
    required this.scale,
    required this.onScaleTap,
  });

  final GpaResult semester;
  final GpaResult cumulative;
  final GradingScale scale;
  final VoidCallback onScaleTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hero = HeroColors.of(context);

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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _Score(
                      label: scale.unit == '%' ? 'SEMESTER %' : 'SEMESTER GPA',
                      gpa: semester.gpa,
                      suffix: scale.unit,
                      caption: semester.hasGpa
                          ? '${semester.credits} credits'
                          : 'No graded courses',
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 70,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    color: hero.track,
                  ),
                  Expanded(
                    child: _Score(
                      label: scale.unit == '%' ? 'OVERALL %' : 'CGPA',
                      gpa: cumulative.gpa,
                      suffix: scale.unit,
                      caption: cumulative.hasGpa
                          ? '${cumulative.credits} credits'
                          : 'No graded courses',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                semester.hasGpa
                    ? '${formatPoints(semester.qualityPoints)} quality points this semester'
                    : 'Add graded courses to see your GPA.',
                style: theme.textTheme.bodySmall?.copyWith(color: hero.muted),
              ),
              const SizedBox(height: AppSpacing.md - 4),
              GestureDetector(
                onTap: onScaleTap,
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
                      Icon(Icons.grading_outlined, size: 16, color: hero.ink),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          scale.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: hero.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(Icons.edit_outlined, size: 14, color: hero.muted),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Planning estimate. Not an official result.',
                style: theme.textTheme.labelSmall?.copyWith(color: hero.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Score extends StatelessWidget {
  const _Score({
    required this.label,
    required this.gpa,
    required this.caption,
    this.suffix = '',
  });

  final String label;
  final double? gpa;
  final String caption;

  /// "%" on a percentage scale.
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hero = HeroColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: hero.muted,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 4),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: gpa ?? 0),
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              gpa == null ? '—' : '${value.toStringAsFixed(2)}$suffix',
              style: theme.textTheme.displaySmall?.copyWith(
                color: hero.ink,
                fontSize: 38,
              ),
            ),
          ),
        ),
        Text(
          caption,
          style: theme.textTheme.labelMedium?.copyWith(color: hero.muted),
        ),
      ],
    );
  }
}

class _SemestersCard extends StatelessWidget {
  const _SemestersCard({
    required this.breakdown,
    required this.counts,
    required this.summaries,
    required this.selected,
    required this.cumulative,
    required this.scale,
    required this.onSelect,
    required this.onEditResult,
    required this.onAdd,
  });

  final List<SemesterGpa> breakdown;
  final Map<String, int> counts;
  final Map<String, GradeRecord> summaries;
  final String selected;
  final GpaResult cumulative;
  final GradingScale scale;
  final ValueChanged<String> onSelect;
  final ValueChanged<GradeRecord> onEditResult;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.history, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'All semesters',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            breakdown.isEmpty
                ? 'Add the results of your earlier semesters, one by one, and your CGPA is worked out from all of them.'
                : 'Tap a semester to see its courses. Your CGPA is worked out from all of them.',
            style: theme.textTheme.bodySmall,
          ),
          if (breakdown.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            for (final s in breakdown)
              _SemesterRow(
                semester: s,
                courseCount: counts[s.semester] ?? 0,
                summary: summaries[s.semester],
                isSelected: s.semester == selected,
                scale: scale,
                onTap: () => onSelect(s.semester),
                onEditResult: onEditResult,
              ),
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    scale.unit == '%' ? 'Overall percentage' : 'CGPA',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                Text(
                  formatGpaIn(scale, cumulative.gpa),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: scheme.primary,
                  ),
                ),
              ],
            ),
            Text(
              '${cumulative.credits} credits in ${breakdown.length} ${breakdown.length == 1 ? 'semester' : 'semesters'}',
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Add a previous semester',
            icon: Icons.add,
            variant: AppButtonVariant.secondary,
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}

class _SemesterRow extends StatelessWidget {
  const _SemesterRow({
    required this.semester,
    required this.courseCount,
    required this.summary,
    required this.isSelected,
    required this.scale,
    required this.onTap,
    required this.onEditResult,
  });

  final SemesterGpa semester;
  final int courseCount;
  final GradeRecord? summary;
  final bool isSelected;
  final GradingScale scale;
  final VoidCallback onTap;
  final ValueChanged<GradeRecord> onEditResult;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final result = semester.result;
    final s = summary;

    final detail = StringBuffer();
    if (result.hasGpa) {
      detail.write('${result.credits} credits');
    } else {
      detail.write('No graded courses');
    }
    if (s != null && courseCount == 1) {
      detail.write(' · result only');
    } else {
      detail.write(' · $courseCount ${courseCount == 1 ? 'entry' : 'entries'}');
    }

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: isSelected
            ? scheme.primary.withValues(alpha: 0.08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        semester.semester,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: isSelected ? scheme.primary : null,
                        ),
                      ),
                      Text(detail.toString(), style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatGpaIn(scale, result.gpa),
                  style: theme.textTheme.titleMedium,
                ),
                if (s != null && courseCount == 1)
                  IconButton(
                    tooltip: 'Edit this result',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.edit_outlined,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                    onPressed: () => onEditResult(s),
                  )
                else
                  Icon(
                    isSelected ? Icons.check_circle : Icons.chevron_right,
                    color: isSelected
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ImportBanner extends StatelessWidget {
  const _ImportBanner({
    required this.count,
    required this.semester,
    required this.onAdd,
  });

  final int count;
  final String semester;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 44,
                width: 44,
                decoration: BoxDecoration(
                  color: scheme.secondary.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.library_add_outlined,
                  color: scheme.secondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$count ${count == 1 ? 'course' : 'courses'} from $semester',
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      'Not in your calculator yet.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md - 2),
          AppButton(
            label: 'Add them to the calculator',
            icon: Icons.add,
            variant: AppButtonVariant.secondary,
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}

class _GradeTile extends StatelessWidget {
  const _GradeTile({
    required this.record,
    required this.scale,
    required this.onTap,
    required this.onGradeTap,
  });

  final GradeRecord record;
  final GradingScale scale;
  final VoidCallback onTap;
  final VoidCallback onGradeTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final points = record.pointsIn(scale);

    Widget? badge;
    if (!record.included) {
      badge = const StatusBadge(
        label: 'Not counted',
        tone: BadgeTone.neutral,
        icon: Icons.block,
      );
    } else if (points == null) {
      badge = StatusBadge(
        label: record.hasGrade ? 'Grade not in this scale' : 'No grade yet',
        tone: BadgeTone.warning,
        icon: Icons.hourglass_empty,
      );
    }

    if (badge == null && record.isOfficial) {
      badge = const StatusBadge(
        label: 'From university',
        tone: BadgeTone.info,
        icon: Icons.school_outlined,
      );
    }

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Opacity(
              opacity: record.included ? 1 : 0.6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (record.courseCode.isNotEmpty)
                    Text(
                      record.courseCode.toUpperCase(),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  Text(
                    record.courseName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    record.isSummary
                        ? '${record.creditHours} credit ${record.creditHours == 1 ? 'hour' : 'hours'} · total typed in directly'
                        : '${record.creditHours} credit ${record.creditHours == 1 ? 'hour' : 'hours'}',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (badge != null) ...[const SizedBox(height: 8), badge],
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          _GradeButton(
            record: record,
            points: points,
            scale: scale,
            onTap: onGradeTap,
          ),
        ],
      ),
    );
  }
}

class _GradeButton extends StatelessWidget {
  const _GradeButton({
    required this.record,
    required this.points,
    required this.scale,
    required this.onTap,
  });

  final GradeRecord record;
  final double? points;
  final GradingScale scale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final p = points;

    return Semantics(
      button: true,
      label: p == null
          ? 'Add grade'
          : 'Change grade, currently ${record.gradeText()}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: p == null
            ? Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: scheme.primary, width: 1.4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add, size: 18, color: scheme.primary),
                    const SizedBox(width: 4),
                    Text(
                      'Grade',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.primary,
                      ),
                    ),
                  ],
                ),
              )
            : Container(
                width: 72,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: gradeColor(
                    context,
                    p,
                    scale.maxPoints,
                  ).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Column(
                  children: [
                    Text(
                      record.gradeText(),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: gradeColor(context, p, scale.maxPoints),
                      ),
                    ),
                    Text(
                      scale.hasLetters
                          ? '${formatPoints(p)} pts'
                          : (scale.unit == '%' ? 'percent' : 'marks'),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 20, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _ExplainCard extends StatelessWidget {
  const _ExplainCard({
    required this.semesterLabel,
    required this.semester,
    required this.cumulative,
    required this.breakdown,
    required this.scale,
  });

  final String semesterLabel;
  final GpaResult semester;
  final GpaResult cumulative;
  final List<SemesterGpa> breakdown;
  final GradingScale scale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall;
    final notCounted = [
      ...cumulative.excluded.map((r) => (r, 'turned off')),
      ...cumulative.ungraded.map((r) => (r, 'no usable grade')),
    ];

    return AppCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          leading: Icon(Icons.functions, color: scheme.primary),
          title: Text(
            'How this is calculated',
            style: theme.textTheme.titleSmall,
          ),
          subtitle: Text(
            "See exactly which courses are included",
            style: muted,
          ),
          children: [
            Text('$semesterLabel GPA', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            if (semester.counted.isEmpty)
              Text('No graded courses are counted this semester.', style: muted)
            else ...[
              for (final r in semester.counted)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          r.courseCode.isEmpty
                              ? r.courseName
                              : r.courseCode.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      Text(
                        '${r.creditHours} × ${formatPoints(r.pointsIn(scale)!)} = ${formatPoints(r.pointsIn(scale)! * r.creditHours)}',
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
              const Divider(height: 20),
              Text(
                '${scale.unit == '%' ? 'Average' : 'GPA'} = ${formatPoints(semester.qualityPoints)} ÷ ${semester.credits} = ${formatGpaIn(scale, semester.gpa)}',
                style: theme.textTheme.titleSmall,
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Text('Cumulative (CGPA)', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            if (breakdown.isEmpty)
              Text('Nothing to add up yet.', style: muted)
            else ...[
              for (final s in breakdown)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${s.semester} · ${s.result.credits} credits',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      Text(
                        '${formatPoints(s.result.qualityPoints)} pts · ${formatGpaIn(scale, s.result.gpa)}',
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
              const Divider(height: 20),
              Text(
                '${scale.unit == '%' ? 'Overall' : 'CGPA'} = ${formatPoints(cumulative.qualityPoints)} ÷ ${cumulative.credits} = ${formatGpaIn(scale, cumulative.gpa)}',
                style: theme.textTheme.titleSmall,
              ),
            ],
            if (notCounted.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text('Not counted', style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              for (final item in notCounted)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '${item.$1.courseCode.isEmpty ? item.$1.courseName : item.$1.courseCode.toUpperCase()} (${item.$1.semester}) · ${item.$2}',
                    style: muted,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
