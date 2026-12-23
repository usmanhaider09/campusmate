import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/exam.dart';
import '../../shared/exam_card.dart';
import '../../shared/exam_providers.dart';
import '../university/university_providers.dart';

/// The exams of the university courses the student joined.
class ExamsScreen extends ConsumerWidget {
  const ExamsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exams = ref.watch(universityExamsProvider);
    final ids = ref.watch(myCourseIdsProvider);

    Widget body;
    if (exams.hasError || ids.hasError) {
      body = const EmptyState(
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load your exams",
        message: 'Check your connection, and that the latest firestore.rules are published.',
      );
    } else if (exams.value == null || ids.value == null) {
      body = const LoadingIndicator();
    } else {
      final joined = ids.value!;
      final mine = exams.value!
          .where((e) => joined.contains(e.courseId))
          .toList();

      if (joined.isEmpty) {
        body = EmptyState(
          icon: Icons.school_outlined,
          title: 'Join a course first',
          message: 'The exams of the university courses you join appear here.',
          actionLabel: 'Browse courses',
          onAction: () => context.go('/student/more/university'),
        );
      } else if (mine.isEmpty) {
        body = const EmptyState(
          icon: Icons.event_note_outlined,
          title: 'No exams scheduled yet',
          message: 'When your university adds an exam for one of your courses, it appears here.',
        );
      } else {
        final now = DateTime.now();
        final upcoming = mine.where((e) => e.endsAt.isAfter(now)).toList();
        final past = mine.where((e) => !e.endsAt.isAfter(now)).toList()
          ..sort((a, b) => b.startsAt.compareTo(a.startsAt));

        Widget card(Exam e, {required bool isPast}) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md - 4),
          child: ExamCard(exam: e, past: isPast),
        );

        body = ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (upcoming.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: AppSpacing.md),
                child: Text('No upcoming exams. Enjoy the break!'),
              )
            else ...[
              SectionHeader(title: 'Upcoming (${upcoming.length})'),
              for (final e in upcoming) card(e, isPast: false),
            ],
            if (past.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              SectionHeader(title: 'Past (${past.length})'),
              for (final e in past) card(e, isPast: true),
            ],
          ],
        );
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Exam schedule')),
      body: body,
    );
  }
}
