import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/grading_scales.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/grade_record.dart';
import '../../../data/repositories/grade_repository.dart';
import '../../auth/auth_controller.dart';
import '../courses/semester_sheet.dart';
import 'gpa_providers.dart';

/// Add (no [recordId]) or edit the result of a previous semester, typed in
/// directly as its GPA and total credits. Use it for old semesters whose
/// individual courses you do not want to enter one by one.
class SemesterResultScreen extends ConsumerWidget {
  const SemesterResultScreen({super.key, this.recordId});

  final String? recordId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (recordId == null) return const _SemesterResultForm();

    return ref
        .watch(gradesProvider)
        .when(
          loading: () => const Scaffold(body: LoadingIndicator()),
          error: (error, stack) => Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.cloud_off_outlined,
              title: "Couldn't load this result",
              message: 'Check your connection and try again.',
            ),
          ),
          data: (list) {
            final matches = list.where((g) => g.id == recordId);
            if (matches.isEmpty) {
              return Scaffold(
                appBar: AppBar(),
                body: EmptyState(
                  icon: Icons.search_off,
                  title: 'Result not found',
                  message: 'It may have been deleted.',
                  actionLabel: 'Go back',
                  onAction: () => context.pop(),
                ),
              );
            }
            return _SemesterResultForm(initial: matches.first);
          },
        );
  }
}

class _SemesterResultForm extends ConsumerStatefulWidget {
  const _SemesterResultForm({this.initial});

  final GradeRecord? initial;

  @override
  ConsumerState<_SemesterResultForm> createState() =>
      _SemesterResultFormState();
}

class _SemesterResultFormState extends ConsumerState<_SemesterResultForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _semester;
  late final TextEditingController _credits;
  late final TextEditingController _points;
  late bool _included;

  bool _touched = false;
  bool _loading = false;
  String? _error;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final r = widget.initial;
    _semester = TextEditingController(text: r?.semester ?? '');
    _credits = TextEditingController(
      text: r == null ? '' : r.creditHours.toString(),
    );
    _points = TextEditingController(
      text: r?.customPoints == null ? '' : formatPoints(r!.customPoints!),
    );
    _included = r?.included ?? true;
  }

  @override
  void dispose() {
    _semester.dispose();
    _credits.dispose();
    _points.dispose();
    super.dispose();
  }

  void _touch() {
    if (!_touched) setState(() => _touched = true);
  }

  void _setSemester(String value) {
    setState(() {
      _semester.text = value;
      _touched = true;
    });
  }

  Future<void> _pickTermAndYear() async {
    final counts = <String, int>{};
    for (final g in ref.read(gradesProvider).value ?? const <GradeRecord>[]) {
      counts[g.semester] = (counts[g.semester] ?? 0) + 1;
    }
    final current = _semester.text.trim();
    final picked = await showSemesterSheet(
      context,
      selected: current,
      counts: counts,
    );
    if (picked != null && mounted) _setSemester(picked);
  }

  double? _parsePoints() =>
      double.tryParse(_points.text.trim().replaceAll(',', '.'));

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final uid = ref.read(authControllerProvider).user?.uid;
    if (uid == null) return;

    final semester = _semester.text.trim();
    final initial = widget.initial;

    // One semester should be either typed in as a total, or entered course
    // by course, never both, or its credits would be counted twice.
    final existing = (ref.read(gradesProvider).value ?? const <GradeRecord>[])
        .where((g) => g.semester == semester && g.id != (initial?.id ?? ''));
    if (existing.any((g) => !g.isSummary)) {
      setState(
        () => _error =
            '"$semester" already has courses with grades. Pick a different semester, or edit those courses instead.',
      );
      return;
    }
    if (existing.any((g) => g.isSummary)) {
      setState(
        () => _error =
            '"$semester" already has a result. Edit that one, or pick a different semester.',
      );
      return;
    }

    final record = GradeRecord.semesterResult(
      id: initial?.id ?? '',
      semester: semester,
      credits: int.parse(_credits.text.trim()),
      points: _parsePoints()!,
      included: _included,
    );

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(gradeRepositoryProvider).save(uid, record);
      messenger.showSnackBar(
        SnackBar(
          content: Text(_isEditing ? 'Changes saved' : 'Semester result added'),
        ),
      );
      if (mounted) router.pop();
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  Future<void> _delete() async {
    final r = widget.initial;
    if (r == null) return;
    final ok = await showConfirmDialog(
      context,
      title: 'Remove this result?',
      message:
          'The result for "${r.semester}" will be removed from your CGPA. Your courses are not affected.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok || !mounted) return;

    final uid = ref.read(authControllerProvider).user?.uid;
    if (uid == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    try {
      await ref.read(gradeRepositoryProvider).delete(uid, r.id);
      messenger.showSnackBar(const SnackBar(content: Text('Removed')));
      router.pop();
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final scale = ref.watch(gradingScaleProvider);
    final isPercent = scale.unit == '%';
    final resultLabel = isPercent
        ? 'Semester percentage'
        : 'Semester GPA (SGPA)';
    final typed = _semester.text.trim();

    return PopScope(
      canPop: !_touched,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final discard = await showConfirmDialog(
          context,
          title: 'Discard your changes?',
          message: 'This result has not been saved.',
          confirmLabel: 'Discard',
          cancelLabel: 'Keep editing',
          destructive: true,
        );
        if (discard && context.mounted) context.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _isEditing ? 'Edit semester result' : 'Add previous semester',
          ),
          actions: [
            if (_isEditing)
              IconButton(
                tooltip: 'Remove result',
                icon: const Icon(Icons.delete_outline),
                onPressed: _loading ? null : _delete,
              ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.md - 4,
            ),
            child: AppButton(
              label: _isEditing ? 'Save changes' : 'Save result',
              isLoading: _loading,
              onPressed: _save,
            ),
          ),
        ),
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null) ...[
                      ErrorBanner(message: _error!),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    ...staggered(
                      [
                        FormSection(
                          title: 'Semester',
                          subtitle: 'Type the result you already received. Your CGPA adds it together with your other semesters.',
                          children: [
                            AppTextField(
                              label: 'Semester name',
                              hint: 'e.g. Semester 1, or Fall 2024',
                              controller: _semester,
                              prefixIcon: Icons.calendar_month_outlined,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              maxLength: 40,
                              onChanged: (_) => setState(() => _touched = true),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Enter or choose the semester.'
                                  : null,
                            ),
                            LabeledField(
                              label: 'Quick pick',
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (var i = 1; i <= 10; i++)
                                    ChoiceChip(
                                      label: Text('Semester $i'),
                                      selected: typed == 'Semester $i',
                                      onSelected: (_) =>
                                          _setSemester('Semester $i'),
                                    ),
                                  ActionChip(
                                    avatar: Icon(
                                      Icons.event_note_outlined,
                                      size: 18,
                                      color: scheme.primary,
                                    ),
                                    label: const Text('Term & year'),
                                    onPressed: _pickTermAndYear,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        FormSection(
                          title: 'Result',
                          subtitle: scale.name,
                          children: [
                            AppTextField(
                              label: resultLabel,
                              hint: scale.pointsHint,
                              helper:
                                  'Between 0 and ${formatMax(scale.maxPoints)} on this scale.',
                              controller: _points,
                              prefixIcon: Icons.grade_outlined,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              textInputAction: TextInputAction.next,
                              onChanged: (_) => _touch(),
                              validator: (v) {
                                final p = double.tryParse(
                                  (v ?? '').trim().replaceAll(',', '.'),
                                );
                                if (p == null) {
                                  return 'Enter the result as a number.';
                                }
                                if (p < 0 || p > scale.maxPoints) {
                                  return 'Must be between 0 and ${formatMax(scale.maxPoints)}.';
                                }
                                return null;
                              },
                            ),
                            AppTextField(
                              label: 'Total credit hours of that semester',
                              hint: 'e.g. 18',
                              helper: 'Used as the weight when your CGPA is worked out.',
                              controller: _credits,
                              prefixIcon: Icons.numbers,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.done,
                              maxLength: 3,
                              onChanged: (_) => _touch(),
                              validator: (v) {
                                final n = int.tryParse((v ?? '').trim());
                                if (n == null || n < 1 || n > 200) {
                                  return 'Enter the credit hours (1 to 200).';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                        FormSection(
                          title: 'Calculation',
                          children: [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'Count in CGPA',
                                style: theme.textTheme.titleSmall,
                              ),
                              subtitle: Text(
                                'Turn this off if this semester should not be part of your CGPA.',
                                style: theme.textTheme.bodySmall,
                              ),
                              value: _included,
                              onChanged: (v) => setState(() {
                                _included = v;
                                _touched = true;
                              }),
                            ),
                          ],
                        ),
                      ],
                      startMs: 50,
                      gap: AppSpacing.md,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
