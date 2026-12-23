import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/link_utils.dart';
import '../../core/utils/time_format.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/assessment.dart';
import '../../data/models/course_content.dart';
import '../../data/models/enrollment.dart';
import '../../data/repositories/assessment_repository.dart';
import '../../data/repositories/course_content_repository.dart';
import '../../data/repositories/course_records_repository.dart';
import '../auth/auth_controller.dart';
import '../shared/assessment_providers.dart';
import 'teacher_providers.dart';

enum _Filter { all, handedIn, late, missing, graded }

typedef _Row = ({Enrollment student, Submission? sub, SubmissionStatus status});

/// Who handed in one assignment, who is late or missing, and their marks.
class AssignmentSubmissionsScreen extends ConsumerStatefulWidget {
  const AssignmentSubmissionsScreen({
    super.key,
    required this.courseId,
    required this.assignmentId,
  });

  final String courseId;
  final String assignmentId;

  @override
  ConsumerState<AssignmentSubmissionsScreen> createState() =>
      _AssignmentSubmissionsScreenState();
}

class _AssignmentSubmissionsScreenState
    extends ConsumerState<AssignmentSubmissionsScreen> {
  _Filter _filter = _Filter.all;

  String _filterLabel(_Filter f) => switch (f) {
    _Filter.all => 'All',
    _Filter.handedIn => 'Handed in',
    _Filter.late => 'Late',
    _Filter.missing => 'Missing',
    _Filter.graded => 'Graded',
  };

  Future<void> _open(
    CourseAssignment assignment,
    Enrollment student,
    Submission? sub,
  ) async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _GradeSheet(
        courseId: widget.courseId,
        assignment: assignment,
        student: student,
        submission: sub,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final key = (courseId: widget.courseId, assignmentId: widget.assignmentId);
    final assignments = ref.watch(courseAssignmentsProvider(widget.courseId));
    final students = ref.watch(enrollmentsProvider(widget.courseId));
    final subs = ref.watch(submissionsProvider(key));

    if (assignments.hasError || students.hasError || subs.hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Submissions')),
        body: const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load submissions",
          message: 'Check your connection, and that the latest firestore.rules are published.',
        ),
      );
    }
    if (assignments.value == null ||
        students.value == null ||
        subs.value == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Submissions')),
        body: const LoadingIndicator(),
      );
    }

    final matches = assignments.value!.where(
      (x) => x.id == widget.assignmentId,
    );
    if (matches.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Submissions')),
        body: const EmptyState(
          icon: Icons.search_off,
          title: 'Assignment not found',
          message: 'It may have been deleted.',
        ),
      );
    }
    final assignment = matches.first;

    final now = DateTime.now();
    final subBy = {for (final s in subs.value!) s.studentUid: s};
    final rows = <_Row>[
      for (final st in students.value!)
        (
          student: st,
          sub: subBy[st.studentUid],
          status: submissionStatus(subBy[st.studentUid], assignment.dueAt, now),
        ),
    ];

    bool isLate(Submission? s) => s?.isLateFor(assignment.dueAt) ?? false;
    bool matchesFilter(_Row r, _Filter f) => switch (f) {
      _Filter.all => true,
      _Filter.handedIn => r.sub?.hasFile ?? false,
      _Filter.late => isLate(r.sub),
      _Filter.missing => r.status == SubmissionStatus.missing,
      _Filter.graded => r.sub?.isGraded ?? false,
    };
    int count(_Filter f) => rows.where((r) => matchesFilter(r, f)).length;
    final shown = rows.where((r) => matchesFilter(r, _filter)).toList();

    final maxMarks = assignment.maxMarks;

    return Scaffold(
      appBar: AppBar(title: const Text('Submissions')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(assignment.title, style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Due ${formatShortDate(assignment.dueAt)} · ${formatTime(assignment.dueAt)}',
                  style: theme.textTheme.bodySmall,
                ),
                if (maxMarks != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  StatusBadge(
                    label: 'Total marks: ${formatMarks(maxMarks)}',
                    tone: BadgeTone.info,
                    icon: Icons.grade_outlined,
                  ),
                ],
                if (assignment.hasAttachment) ...[
                  const SizedBox(height: AppSpacing.md - 4),
                  AppButton(
                    label: 'Open assignment file',
                    icon: Icons.open_in_new,
                    variant: AppButtonVariant.secondary,
                    onPressed: () =>
                        openLink(context, assignment.attachmentUrl),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in _Filter.values)
                ChoiceChip(
                  label: Text('${_filterLabel(f)} ${count(f)}'),
                  selected: _filter == f,
                  onSelected: (_) => setState(() => _filter = f),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (rows.isEmpty)
            const EmptyState(
              icon: Icons.groups_outlined,
              title: 'No students yet',
              message: 'Students appear here once they join this course.',
            )
          else if (shown.isEmpty)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Center(child: Text('No students in this group.')),
            )
          else
            for (final r in shown) ...[
              _StudentTile(
                row: r,
                assignment: assignment,
                onTap: () => _open(assignment, r.student, r.sub),
              ),
              const SizedBox(height: AppSpacing.md - 4),
            ],
        ],
      ),
    );
  }
}

class _StudentTile extends StatelessWidget {
  const _StudentTile({
    required this.row,
    required this.assignment,
    required this.onTap,
  });

  final _Row row;
  final CourseAssignment assignment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final st = row.student;
    final sub = row.sub;
    final due = assignment.dueAt;

    final String detail;
    final StatusBadge badge;
    switch (row.status) {
      case SubmissionStatus.graded:
        final total = assignment.maxMarks;
        detail =
            'Marks: ${formatMarks(sub!.marks!)}${total != null ? ' / ${formatMarks(total)}' : ''}'
            '${sub.isLateFor(due) ? ' · handed in late' : ''}';
        badge = const StatusBadge(
          label: 'Graded',
          tone: BadgeTone.success,
          icon: Icons.check_circle_outline,
        );
      case SubmissionStatus.submitted:
        final at = sub!.submittedAt;
        detail = at == null
            ? 'Handed in just now'
            : 'Handed in ${formatShortDate(at)} · ${formatTime(at)}';
        badge = const StatusBadge(
          label: 'Submitted',
          tone: BadgeTone.info,
          icon: Icons.task_alt,
        );
      case SubmissionStatus.late:
        final late = sub!.submittedAt!.difference(due);
        detail = 'Late by ${lateByText(late)}';
        badge = const StatusBadge(
          label: 'Late',
          tone: BadgeTone.warning,
          icon: Icons.schedule,
        );
      case SubmissionStatus.missing:
        detail = 'Nothing handed in';
        badge = const StatusBadge(
          label: 'Missing',
          tone: BadgeTone.danger,
          icon: Icons.error_outline,
        );
      case SubmissionStatus.pending:
        detail = 'Not handed in yet';
        badge = const StatusBadge(label: 'Pending');
    }

    final name = st.studentName.trim();
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? 'Unnamed student' : name,
                  style: theme.textTheme.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (st.studentNumber.isNotEmpty)
                  Text(st.studentNumber, style: theme.textTheme.bodySmall),
                Text(detail, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          badge,
          const SizedBox(width: AppSpacing.xs),
          Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
        ],
      ),
    );
  }
}

class _GradeSheet extends ConsumerStatefulWidget {
  const _GradeSheet({
    required this.courseId,
    required this.assignment,
    required this.student,
    required this.submission,
  });

  final String courseId;
  final CourseAssignment assignment;
  final Enrollment student;
  final Submission? submission;

  @override
  ConsumerState<_GradeSheet> createState() => _GradeSheetState();
}

class _GradeSheetState extends ConsumerState<_GradeSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _marks = TextEditingController(
    text: widget.submission?.marks == null
        ? ''
        : formatMarks(widget.submission!.marks!),
  );
  late final TextEditingController _outOf = TextEditingController();
  late final TextEditingController _feedback = TextEditingController(
    text: widget.submission?.feedback ?? '',
  );
  bool _saving = false;

  /// The assignment has no total marks yet, so the teacher must give them.
  bool get _needsTotal => widget.assignment.maxMarks == null;

  @override
  void dispose() {
    _marks.dispose();
    _outOf.dispose();
    _feedback.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  double? get _total => _needsTotal
      ? double.tryParse(_outOf.text.trim())
      : widget.assignment.maxMarks;

  String? _validateOutOf(String? v) {
    final n = double.tryParse((v ?? '').trim());
    if (n == null || n <= 0) return 'Enter the total marks.';
    if (n > 1000) return 'That is too many marks.';
    return null;
  }

  String? _validateMarks(String? v) {
    final text = (v ?? '').trim();
    if (text.isEmpty) return 'Enter the marks.';
    final n = double.tryParse(text);
    if (n == null) return 'Enter a number.';
    if (n < 0) return 'Cannot be negative.';
    final total = _total;
    if (total != null && n > total) {
      return 'More than the total (${formatMarks(total)}).';
    }
    if (n > 1000) return 'That is too many marks.';
    return null;
  }

  Future<void> _write({
    required double? marks,
    required String feedback,
  }) async {
    final user = ref.read(authControllerProvider).user;
    if (user == null) return;
    setState(() => _saving = true);
    try {
      // Save the total on the assignment first, so these marks can count.
      if (_needsTotal && marks != null) {
        await ref
            .read(courseContentRepositoryProvider)
            .setAssignmentMaxMarks(
              widget.courseId,
              widget.assignment.id,
              double.parse(_outOf.text.trim()),
            );
      }
      await ref
          .read(assessmentRepositoryProvider)
          .grade(
            courseId: widget.courseId,
            assignmentId: widget.assignment.id,
            studentUid: widget.student.studentUid,
            studentName: widget.student.studentName,
            studentNumber: widget.student.studentNumber,
            marks: marks,
            feedback: feedback,
            gradedBy: user.uid,
            exists: widget.submission != null,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on AppException catch (e) {
      if (mounted) setState(() => _saving = false);
      _snack(e.message);
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await _write(
      marks: double.parse(_marks.text.trim()),
      feedback: _feedback.text.trim(),
    );
  }

  Future<void> _clear() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Clear these marks?',
      message: '${widget.student.studentName} will show as not marked.',
      confirmLabel: 'Clear',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _write(marks: null, feedback: _feedback.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inset = MediaQuery.of(context).viewInsets.bottom;
    final s = widget.student;
    final sub = widget.submission;
    final total = widget.assignment.maxMarks;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg - 4,
        0,
        AppSpacing.lg - 4,
        AppSpacing.lg - 4 + inset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.studentName.isEmpty ? 'Student' : s.studentName,
                style: theme.textTheme.titleLarge,
              ),
              if (s.studentNumber.isNotEmpty)
                Text(s.studentNumber, style: theme.textTheme.bodySmall),
              const SizedBox(height: AppSpacing.md),
              if (sub != null && sub.hasFile)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          sub.isLateFor(widget.assignment.dueAt)
                              ? StatusBadge(
                                  label:
                                      'Late by ${lateByText(sub.submittedAt!.difference(widget.assignment.dueAt))}',
                                  tone: BadgeTone.warning,
                                  icon: Icons.schedule,
                                )
                              : const StatusBadge(
                                  label: 'On time',
                                  tone: BadgeTone.success,
                                  icon: Icons.task_alt,
                                ),
                          if (sub.submittedAt != null)
                            Text(
                              '${formatShortDate(sub.submittedAt!)} · ${formatTime(sub.submittedAt!)}',
                              style: theme.textTheme.bodySmall,
                            ),
                        ],
                      ),
                      if (sub.note.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Note: ${sub.note}',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        providerOf(sub.link)?.name ?? 'Link',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppButton(
                        label: 'Open submission',
                        icon: Icons.open_in_new,
                        variant: AppButtonVariant.secondary,
                        onPressed: () => openLink(context, sub.link),
                      ),
                    ],
                  ),
                )
              else
                Text(
                  'Nothing was handed in. You can still give marks, for example for work handed in on paper, or 0 for work that was never handed in.',
                  style: theme.textTheme.bodyMedium,
                ),
              const SizedBox(height: AppSpacing.md),
              if (_needsTotal) ...[
                AppTextField(
                  label: 'Total marks of this assignment',
                  hint: 'e.g. 10',
                  helper: 'It is not set yet. It is needed for the marks to count in the course total, and applies to every student.',
                  controller: _outOf,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  validator: _validateOutOf,
                ),
                const SizedBox(height: AppSpacing.md - 4),
              ],
              AppTextField(
                label: total == null
                    ? 'Marks'
                    : 'Marks (out of ${formatMarks(total)})',
                controller: _marks,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                validator: _validateMarks,
              ),
              const SizedBox(height: AppSpacing.md - 4),
              AppTextField(
                label: 'Feedback (optional)',
                controller: _feedback,
                maxLines: 3,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Save marks',
                icon: Icons.check,
                isLoading: _saving,
                onPressed: _save,
              ),
              if (sub != null && sub.isGraded) ...[
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Clear marks',
                  variant: AppButtonVariant.text,
                  onPressed: _saving ? null : _clear,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
