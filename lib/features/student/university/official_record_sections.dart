import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/marks_to_grade.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/course_records_repository.dart';
import '../../auth/auth_controller.dart';
import '../gpa/gpa_providers.dart';

final _myAttendanceProvider = StreamProvider.autoDispose
    .family<List<MyAttendance>, String>((ref, courseId) {
      final uid = ref.watch(authControllerProvider).user?.uid;
      if (uid == null) return Stream.value(const <MyAttendance>[]);
      return ref
          .watch(courseRecordsRepositoryProvider)
          .watchMyAttendance(courseId, uid);
    });

final _myGradeProvider = StreamProvider.autoDispose
    .family<OfficialGrade?, String>((ref, courseId) {
      final uid = ref.watch(authControllerProvider).user?.uid;
      if (uid == null) return Stream.value(null);
      return ref
          .watch(courseRecordsRepositoryProvider)
          .watchMyGrade(courseId, uid);
    });

/// The student's own official attendance in one university course.
class OfficialAttendanceSection extends ConsumerWidget {
  const OfficialAttendanceSection({super.key, required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(_myAttendanceProvider(courseId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Attendance'),
        records.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: LoadingIndicator(),
          ),
          error: (error, stack) => const _Note(
            'Could not load attendance. Publish the latest firestore.rules.',
          ),
          data: (list) => list.isEmpty
              ? const _Note('Your teacher has not marked attendance yet.')
              : _AttendanceSummary(list: list),
        ),
      ],
    );
  }
}

class _AttendanceSummary extends StatelessWidget {
  const _AttendanceSummary({required this.list});

  final List<MyAttendance> list;

  BadgeTone _tone(OfficialAttendance s) => switch (s) {
    OfficialAttendance.present => BadgeTone.success,
    OfficialAttendance.absent => BadgeTone.danger,
    OfficialAttendance.late => BadgeTone.warning,
  };

  String _label(OfficialAttendance s) => switch (s) {
    OfficialAttendance.present => 'Present',
    OfficialAttendance.absent => 'Absent',
    OfficialAttendance.late => 'Late',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    int count(OfficialAttendance s) => list.where((e) => e.status == s).length;

    final present = count(OfficialAttendance.present);
    final absent = count(OfficialAttendance.absent);
    final late = count(OfficialAttendance.late);
    final attended = present + late;
    final percent = (attended * 100 / list.length).round();
    final recent = list.take(8).toList();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('$percent%', style: theme.textTheme.headlineMedium),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'attended $attended of ${list.length} classes',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(value: percent / 100, minHeight: 8),
          ),
          const SizedBox(height: AppSpacing.md - 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StatusBadge(label: '$present present', tone: BadgeTone.success),
              StatusBadge(label: '$absent absent', tone: BadgeTone.danger),
              StatusBadge(label: '$late late', tone: BadgeTone.warning),
            ],
          ),
          const SizedBox(height: AppSpacing.md - 4),
          Text(
            'Present and late count as attended.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Recent classes', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          for (final e in recent)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      formatShortDate(e.date),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  StatusBadge(label: _label(e.status), tone: _tone(e.status)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The student's own official grade in one university course, also shown on
/// the grading scale the student uses in the GPA calculator.
class OfficialGradeSection extends ConsumerWidget {
  const OfficialGradeSection({super.key, required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final grade = ref.watch(_myGradeProvider(courseId));
    final scale = ref.watch(gradingScaleProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Grade'),
        grade.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: LoadingIndicator(),
          ),
          error: (error, stack) => const _Note(
            'Could not load your grade. Publish the latest firestore.rules.',
          ),
          data: (g) {
            if (g == null || g.summary.isEmpty) {
              return const _Note('Your teacher has not entered a grade yet.');
            }
            final tint = AppTints.mint;
            final converted = resolveGrade(
              teacherGrade: g.grade,
              marks: g.marks,
              outOf: g.outOf,
              scale: scale,
            );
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
                    child: Icon(Icons.grade_outlined, color: tint.ink(context)),
                  ),
                  const SizedBox(width: AppSpacing.md - 2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(g.summary, style: theme.textTheme.titleLarge),
                        if (converted != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'In your GPA calculator: ${describeConverted(converted, scale)}',
                            style: theme.textTheme.bodyMedium,
                          ),
                          Text(scale.name, style: theme.textTheme.bodySmall),
                        ],
                        if (g.remarks.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(g.remarks, style: theme.textTheme.bodyMedium),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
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
