import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/enrollment.dart';
import '../../data/repositories/course_records_repository.dart';
import '../auth/auth_controller.dart';
import 'teacher_providers.dart';

final _gradesProvider = StreamProvider.autoDispose
    .family<List<OfficialGrade>, String>((ref, courseId) {
      return ref.watch(courseRecordsRepositoryProvider).watchGrades(courseId);
    });

/// The teacher enters marks and a grade for each student of one course.
class EnterGradesScreen extends ConsumerWidget {
  const EnterGradesScreen({super.key, required this.courseId});

  final String courseId;

  Future<void> _open(
    BuildContext context,
    Enrollment student,
    OfficialGrade? existing,
  ) async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          _GradeSheet(courseId: courseId, student: student, existing: existing),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final studentsAsync = ref.watch(enrollmentsProvider(courseId));
    final gradesAsync = ref.watch(_gradesProvider(courseId));
    final students = studentsAsync.value ?? const <Enrollment>[];
    final grades = {
      for (final g in gradesAsync.value ?? const <OfficialGrade>[])
        g.studentUid: g,
    };

    Widget body;
    if (studentsAsync.hasError || gradesAsync.hasError) {
      body = const EmptyState(
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load grades",
        message: 'Check your connection, and that the latest firestore.rules are published.',
      );
    } else if (studentsAsync.value == null || gradesAsync.value == null) {
      body = const LoadingIndicator();
    } else if (students.isEmpty) {
      body = const EmptyState(
        icon: Icons.groups_outlined,
        title: 'No students yet',
        message: 'Share the join code from the Students page. Once students join, you can enter their grades here.',
      );
    } else {
      final graded = students.where((s) => grades.containsKey(s.studentUid));
      body = ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        children: [
          HeroCard(
            tint: AppTints.butter,
            builder: (context, style) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${graded.length} of ${students.length} graded',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: style.strong,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Tap a student to enter or change their marks and grade.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: style.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final s in students) ...[
            _StudentGradeTile(
              student: s,
              grade: grades[s.studentUid],
              onTap: () => _open(context, s, grades[s.studentUid]),
            ),
            const SizedBox(height: AppSpacing.md - 4),
          ],
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Grades')),
      body: body,
    );
  }
}

class _StudentGradeTile extends StatelessWidget {
  const _StudentGradeTile({
    required this.student,
    required this.grade,
    required this.onTap,
  });

  final Enrollment student;
  final OfficialGrade? grade;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = grade;
    final hasGrade = g != null && g.summary.isNotEmpty;

    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.studentName.isEmpty ? 'Student' : student.studentName,
                  style: theme.textTheme.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (student.studentNumber.isNotEmpty)
                  Text(student.studentNumber, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          StatusBadge(
            label: hasGrade ? g.summary : 'Not graded',
            tone: hasGrade ? BadgeTone.success : BadgeTone.neutral,
            icon: hasGrade ? Icons.check_circle_outline : Icons.edit_outlined,
          ),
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
    required this.student,
    required this.existing,
  });

  final String courseId;
  final Enrollment student;
  final OfficialGrade? existing;

  @override
  ConsumerState<_GradeSheet> createState() => _GradeSheetState();
}

class _GradeSheetState extends ConsumerState<_GradeSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _marks;
  late final TextEditingController _outOf;
  late final TextEditingController _grade;
  late final TextEditingController _remarks;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final g = widget.existing;
    _marks = TextEditingController(
      text: (g == null || g.marks == null) ? '' : formatMarks(g.marks!),
    );
    _outOf = TextEditingController(text: formatMarks(g?.outOf ?? 100));
    _grade = TextEditingController(text: g?.grade ?? '');
    _remarks = TextEditingController(text: g?.remarks ?? '');
  }

  @override
  void dispose() {
    _marks.dispose();
    _outOf.dispose();
    _grade.dispose();
    _remarks.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String? _validateOutOf(String? v) {
    final n = double.tryParse((v ?? '').trim());
    if (n == null || n <= 0) return 'Enter a total above 0';
    return null;
  }

  String? _validateMarks(String? v) {
    final text = (v ?? '').trim();
    if (text.isEmpty) {
      return _grade.text.trim().isEmpty ? 'Enter marks or a grade' : null;
    }
    final n = double.tryParse(text);
    if (n == null) return 'Enter a number';
    if (n < 0) return 'Cannot be negative';
    final total = double.tryParse(_outOf.text.trim());
    if (total != null && n > total) return 'More than the total';
    return null;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final user = ref.read(authControllerProvider).user;
    if (user == null) return;

    final marksText = _marks.text.trim();
    setState(() => _saving = true);
    try {
      await ref
          .read(courseRecordsRepositoryProvider)
          .saveGrade(
            courseId: widget.courseId,
            studentUid: widget.student.studentUid,
            studentName: widget.student.studentName,
            marks: marksText.isEmpty ? null : double.parse(marksText),
            outOf: double.parse(_outOf.text.trim()),
            grade: _grade.text.trim(),
            remarks: _remarks.text.trim(),
            gradedBy: user.uid,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on AppException catch (e) {
      if (mounted) setState(() => _saving = false);
      _snack(e.message);
    }
  }

  Future<void> _remove() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Remove this grade?',
      message: '${widget.student.studentName} will show as not graded.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(courseRecordsRepositoryProvider)
          .deleteGrade(widget.courseId, widget.student.studentUid);
      if (mounted) Navigator.of(context).pop(true);
    } on AppException catch (e) {
      if (mounted) setState(() => _saving = false);
      _snack(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inset = MediaQuery.of(context).viewInsets.bottom;
    final s = widget.student;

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
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AppTextField(
                      label: 'Marks',
                      controller: _marks,
                      hint: 'e.g. 87',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      validator: _validateMarks,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md - 4),
                  Expanded(
                    child: AppTextField(
                      label: 'Out of',
                      controller: _outOf,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      validator: _validateOutOf,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md - 4),
              AppTextField(
                label: 'Grade (optional)',
                controller: _grade,
                hint: 'e.g. A, B+',
                helper: "Leave empty and each student's GPA calculator will work out the grade from the marks, using their own grading scale.",
                maxLength: 6,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: AppSpacing.md - 4),
              AppTextField(
                label: 'Remarks (optional)',
                controller: _remarks,
                maxLines: 3,
                maxLength: 300,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Save grade',
                icon: Icons.check,
                isLoading: _saving,
                onPressed: _save,
              ),
              if (widget.existing != null) ...[
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Remove grade',
                  variant: AppButtonVariant.text,
                  onPressed: _saving ? null : _remove,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
