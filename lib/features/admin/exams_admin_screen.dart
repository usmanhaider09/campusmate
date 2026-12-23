import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/exam.dart';
import '../../data/repositories/exam_repository.dart';
import '../shared/exam_card.dart';
import '../shared/exam_providers.dart';

/// The university admin's exam schedule: add, change or delete exams.
class ExamsAdminScreen extends ConsumerWidget {
  const ExamsAdminScreen({super.key});

  Future<void> _delete(BuildContext context, WidgetRef ref, Exam exam) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete this exam?',
      message:
          '${exam.courseName} · ${exam.title} will be removed for everyone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(examRepositoryProvider).delete(exam.id);
    } on AppException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exams = ref.watch(universityExamsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Exam schedule')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/admin/exams/new'),
        icon: const Icon(Icons.add),
        label: const Text('Add exam'),
      ),
      body: exams.when(
        loading: () => const LoadingIndicator(),
        error: (error, stack) => const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load the exam schedule",
          message: 'Check your connection, and that the latest firestore.rules are published.',
        ),
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.event_note_outlined,
              title: 'No exams scheduled',
              message: 'Add an exam and every student who joined that course will see it.',
              actionLabel: 'Add an exam',
              onAction: () => context.push('/admin/exams/new'),
            );
          }

          final now = DateTime.now();
          final upcoming = list.where((e) => e.endsAt.isAfter(now)).toList();
          final past = list.where((e) => !e.endsAt.isAfter(now)).toList()
            ..sort((a, b) => b.startsAt.compareTo(a.startsAt));

          Widget card(Exam e, {required bool isPast}) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md - 4),
            child: ExamCard(
              exam: e,
              past: isPast,
              onTap: () => context.push('/admin/exams/${e.id}/edit'),
              trailing: IconButton(
                tooltip: 'Delete exam',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(context, ref, e),
              ),
            ),
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              96,
            ),
            children: [
              if (upcoming.isNotEmpty) ...[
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
        },
      ),
    );
  }
}
