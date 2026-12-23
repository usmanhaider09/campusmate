import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/link_utils.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/assessment.dart';
import '../../../data/models/course_content.dart';
import '../../../data/repositories/assessment_repository.dart';
import '../../../data/repositories/course_records_repository.dart';
import '../../auth/auth_controller.dart';
import '../../shared/assessment_providers.dart';
import '../../shared/upload_helper.dart';
import '../../teacher/teacher_providers.dart';

/// One assignment as the student sees it: the teacher's file, the hand-in
/// form (a link to the student's file), and the marks once they are given.
class AssignmentSubmitScreen extends ConsumerStatefulWidget {
  const AssignmentSubmitScreen({
    super.key,
    required this.courseId,
    required this.assignmentId,
  });

  final String courseId;
  final String assignmentId;

  @override
  ConsumerState<AssignmentSubmitScreen> createState() =>
      _AssignmentSubmitScreenState();
}

class _AssignmentSubmitScreenState
    extends ConsumerState<AssignmentSubmitScreen> {
  final _formKey = GlobalKey<FormState>();
  final _link = TextEditingController();
  final _note = TextEditingController();
  bool _prefilled = false;
  bool _saving = false;

  @override
  void dispose() {
    _link.dispose();
    _note.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit(CourseAssignment a, Submission? existing) async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final user = ref.read(authControllerProvider).user;
    if (user == null) return;

    if (DateTime.now().isAfter(a.dueAt)) {
      final ok = await showConfirmDialog(
        context,
        title: 'The due date has passed',
        message: 'Your work will be marked as late. Hand it in anyway?',
        confirmLabel: 'Hand in',
      );
      if (!ok || !mounted) return;
    }

    setState(() => _saving = true);
    try {
      await ref
          .read(assessmentRepositoryProvider)
          .submit(
            courseId: widget.courseId,
            assignmentId: widget.assignmentId,
            uid: user.uid,
            studentName: user.name,
            studentNumber: user.studentId,
            link: normalizeLink(_link.text)!,
            note: _note.text.trim(),
          );
      _snack(existing?.hasFile == true ? 'Handed in again' : 'Handed in');
    } on AppException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final key = (courseId: widget.courseId, assignmentId: widget.assignmentId);
    final list = ref.watch(courseAssignmentsProvider(widget.courseId));
    final subAsync = ref.watch(mySubmissionProvider(key));

    if (list.hasError || subAsync.hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Assignment')),
        body: const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load this assignment",
          message: 'Check your connection, and that the latest firestore.rules are published.',
        ),
      );
    }
    if (list.value == null || !subAsync.hasValue) {
      return Scaffold(
        appBar: AppBar(title: const Text('Assignment')),
        body: const LoadingIndicator(),
      );
    }

    final matches = list.value!.where((x) => x.id == widget.assignmentId);
    if (matches.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Assignment')),
        body: const EmptyState(
          icon: Icons.search_off,
          title: 'Assignment not found',
          message: 'Your teacher may have removed it.',
        ),
      );
    }
    final a = matches.first;
    final sub = subAsync.value;

    // Fill the form once with what the student handed in before.
    if (!_prefilled) {
      _prefilled = true;
      if (sub != null && sub.hasFile) {
        _link.text = sub.link;
        _note.text = sub.note;
      }
    }

    final now = DateTime.now();
    final status = submissionStatus(sub, a.dueAt, now);
    final graded = status == SubmissionStatus.graded;
    final pastDue = now.isAfter(a.dueAt);

    return Scaffold(
      appBar: AppBar(title: const Text('Assignment')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md + 4,
          AppSpacing.md,
          AppSpacing.md + 4,
          AppSpacing.lg,
        ),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.title, style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Due ${formatShortDate(a.dueAt)} · ${formatTime(a.dueAt)}',
                  style: theme.textTheme.bodySmall,
                ),
                if (a.maxMarks != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  StatusBadge(
                    label: 'Total marks: ${formatMarks(a.maxMarks!)}',
                    tone: BadgeTone.info,
                    icon: Icons.grade_outlined,
                  ),
                ],
                if (a.description.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md - 4),
                  Text(a.description, style: theme.textTheme.bodyMedium),
                ],
                if (a.hasAttachment) ...[
                  const SizedBox(height: AppSpacing.md - 4),
                  AppButton(
                    label: 'Open assignment file',
                    icon: Icons.open_in_new,
                    variant: AppButtonVariant.secondary,
                    onPressed: () => openLink(context, a.attachmentUrl),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Opens in ${providerOf(a.attachmentUrl)?.name ?? 'your browser'}. Download it from there.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _StatusCard(assignment: a, submission: sub, status: status),
          if (!graded) ...[
            const SizedBox(height: AppSpacing.lg - 4),
            SectionHeader(
              title: sub?.hasFile == true
                  ? 'Hand in again'
                  : 'Hand in your work',
            ),
            if (pastDue)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Text(
                  'The due date has passed. Anything you hand in now is marked late.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            const UploadHelper(),
            const SizedBox(height: AppSpacing.md),
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppTextField(
                    label: 'File link',
                    hint: 'Paste your Google Drive, Dropbox or OneDrive link',
                    controller: _link,
                    prefixIcon: Icons.link,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.next,
                    maxLength: 500,
                    validator: validateFileLink,
                  ),
                  const SizedBox(height: AppSpacing.md - 4),
                  AppTextField(
                    label: 'Note to your teacher (optional)',
                    controller: _note,
                    maxLines: 3,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: sub?.hasFile == true ? 'Hand in again' : 'Submit',
                    icon: Icons.upload_outlined,
                    isLoading: _saving,
                    onPressed: () => _submit(a, sub),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.assignment,
    required this.submission,
    required this.status,
  });

  final CourseAssignment assignment;
  final Submission? submission;
  final SubmissionStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sub = submission;
    final total = assignment.maxMarks;

    if (status == SubmissionStatus.graded && sub != null) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${formatMarks(sub.marks!)}${total != null ? ' / ${formatMarks(total)}' : ''}',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(width: AppSpacing.sm),
                const StatusBadge(
                  label: 'Marked',
                  tone: BadgeTone.success,
                  icon: Icons.check_circle_outline,
                ),
              ],
            ),
            if (sub.isLateFor(assignment.dueAt)) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'You handed this in late.',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (sub.feedback.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md - 4),
              Text(
                'Feedback from your teacher',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(sub.feedback, style: theme.textTheme.bodyMedium),
            ],
            if (sub.hasFile) ...[
              const SizedBox(height: AppSpacing.md - 4),
              AppButton(
                label: 'Open what you handed in',
                icon: Icons.open_in_new,
                variant: AppButtonVariant.secondary,
                onPressed: () => openLink(context, sub.link),
              ),
            ],
          ],
        ),
      );
    }

    final StatusBadge badge;
    final String text;
    switch (status) {
      case SubmissionStatus.submitted:
        badge = const StatusBadge(
          label: 'Handed in',
          tone: BadgeTone.success,
          icon: Icons.task_alt,
        );
        final at = sub?.submittedAt;
        text = at == null
            ? 'Your teacher can now see your work.'
            : 'Handed in ${formatShortDate(at)} · ${formatTime(at)}. You can hand in again until it is marked.';
      case SubmissionStatus.late:
        badge = const StatusBadge(
          label: 'Handed in late',
          tone: BadgeTone.warning,
          icon: Icons.schedule,
        );
        text = 'It was handed in after the due time. Waiting for your teacher to mark it.';
      case SubmissionStatus.missing:
        badge = const StatusBadge(
          label: 'Not handed in',
          tone: BadgeTone.danger,
          icon: Icons.error_outline,
        );
        text = 'The due date has passed and nothing was handed in yet.';
      default:
        badge = const StatusBadge(label: 'Not handed in yet');
        text = 'Hand in before the due time.';
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          badge,
          const SizedBox(height: AppSpacing.sm),
          Text(text, style: theme.textTheme.bodyMedium),
          if (sub != null && sub.hasFile) ...[
            const SizedBox(height: AppSpacing.md - 4),
            AppButton(
              label: 'Open what you handed in',
              icon: Icons.open_in_new,
              variant: AppButtonVariant.secondary,
              onPressed: () => openLink(context, sub.link),
            ),
          ],
        ],
      ),
    );
  }
}
