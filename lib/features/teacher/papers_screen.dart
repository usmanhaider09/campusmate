import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/time_format.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/quiz.dart';
import '../../data/repositories/course_records_repository.dart';
import '../../data/repositories/quiz_repository.dart';
import '../auth/auth_controller.dart';
import '../shared/grading_providers.dart';
import '../shared/quiz_providers.dart';
import 'teacher_providers.dart';

Quiz? _findPaper(List<Quiz> list, String kind) {
  for (final q in list) {
    if (q.id == kind) return q;
  }
  return null;
}

/// The midterm paper and the final paper of one course. Their marks count
/// only in their own part of the course total.
class PapersScreen extends ConsumerWidget {
  const PapersScreen({super.key, required this.courseId});

  final String courseId;

  Future<void> _setUp(
    BuildContext context,
    WidgetRef ref,
    String kind,
    Quiz? existing,
  ) async {
    final result = await showDialog<({double marks, DateTime date})>(
      context: context,
      builder: (_) => _PaperDialog(kind: kind, existing: existing),
    );
    if (result == null || !context.mounted) return;
    final user = ref.read(authControllerProvider).user;
    if (user == null) return;
    try {
      await ref
          .read(quizRepositoryProvider)
          .savePaper(
            courseId: courseId,
            kind: kind,
            date: result.date,
            maxMarks: result.marks,
            authorId: user.uid,
          );
    } on AppException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final quizzes = ref.watch(quizzesProvider(courseId));

    return Scaffold(
      appBar: AppBar(title: const Text('Papers')),
      body: quizzes.when(
        loading: () => const LoadingIndicator(),
        error: (error, stack) => const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load the papers",
          message: 'Check your connection, and that the latest firestore.rules are published.',
        ),
        data: (all) => ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            AppCard(
              child: Text(
                'A course has one midterm paper and one final paper. Their marks count only in their own part of the course total, never together with assignments or quizzes.',
                style: theme.textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            for (final kind in paperIds) ...[
              _PaperCard(
                courseId: courseId,
                kind: kind,
                paper: _findPaper(all, kind),
                onSetUp: () =>
                    _setUp(context, ref, kind, _findPaper(all, kind)),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ],
        ),
      ),
    );
  }
}

class _PaperCard extends ConsumerWidget {
  const _PaperCard({
    required this.courseId,
    required this.kind,
    required this.paper,
    required this.onSetUp,
  });

  final String courseId;
  final String kind;
  final Quiz? paper;
  final VoidCallback onSetUp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final weights = ref.watch(gradingWeightsProvider(courseId)).value;
    final weight = weights == null
        ? null
        : (kind == 'midterm' ? weights.midterm : weights.finalExam);
    final p = paper;
    final results = p == null
        ? null
        : ref
              .watch(quizResultsProvider((courseId: courseId, quizId: kind)))
              .value;
    final students = ref.watch(enrollmentsProvider(courseId)).value;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  quizKindLabel(kind),
                  style: theme.textTheme.titleLarge,
                ),
              ),
              if (weight != null && weight > 0)
                StatusBadge(
                  label: 'Counts ${formatMarks(weight)} of 100',
                  tone: BadgeTone.info,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (p == null) ...[
            Text(
              'Not set up yet. Enter the total marks of the paper first, then you can enter every student\'s marks.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md - 4),
            AppButton(label: 'Set up', icon: Icons.add, onPressed: onSetUp),
          ] else ...[
            Text(
              'Total marks: ${formatMarks(p.maxMarks)} · ${formatShortDate(p.date)}',
              style: theme.textTheme.bodyMedium,
            ),
            if (results != null && students != null) ...[
              const SizedBox(height: AppSpacing.sm),
              StatusBadge(
                label: '${results.length} of ${students.length} entered',
                tone: (students.isNotEmpty && results.length == students.length)
                    ? BadgeTone.success
                    : BadgeTone.neutral,
                icon: Icons.edit_note,
              ),
            ],
            const SizedBox(height: AppSpacing.md - 4),
            AppButton(
              label: 'Enter marks',
              icon: Icons.edit_note,
              onPressed: () => context.push(
                '/teacher/courses/$courseId/quizzes/$kind/results',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Change total marks or date',
              variant: AppButtonVariant.text,
              onPressed: onSetUp,
            ),
          ],
        ],
      ),
    );
  }
}

class _PaperDialog extends StatefulWidget {
  const _PaperDialog({required this.kind, this.existing});

  final String kind;
  final Quiz? existing;

  @override
  State<_PaperDialog> createState() => _PaperDialogState();
}

class _PaperDialogState extends State<_PaperDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _marks = TextEditingController(
    text: widget.existing == null ? '' : formatMarks(widget.existing!.maxMarks),
  );
  late DateTime _date =
      widget.existing?.date ??
      DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);

  @override
  void dispose() {
    _marks.dispose();
    super.dispose();
  }

  String? _validate(String? v) {
    final n = double.tryParse((v ?? '').trim());
    if (n == null || n <= 0) return 'Enter the total marks (more than 0).';
    if (n > 1000) return 'That is too many marks.';
    return null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context)
        .pop((marks: double.parse(_marks.text.trim()), date: _date));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(quizKindLabel(widget.kind)),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppTextField(
                label: 'Total marks of the paper',
                hint: 'e.g. 30',
                controller: _marks,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: _validate,
              ),
              const SizedBox(height: AppSpacing.md - 4),
              Text('Date of the paper', style: theme.textTheme.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: _pickDate,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.event_outlined),
                  ),
                  child: Text(
                    formatFullDate(_date),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}
