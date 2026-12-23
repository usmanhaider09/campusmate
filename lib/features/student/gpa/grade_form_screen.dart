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
import '../courses/course_providers.dart';
import '../courses/semester_sheet.dart';
import 'gpa_providers.dart';
import 'gpa_sheets.dart';

enum _GradeMode { letter, points, none }

/// Add a grade (no [recordId]) or edit an existing one.
class GradeFormScreen extends ConsumerWidget {
  const GradeFormScreen({super.key, this.recordId});

  final String? recordId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (recordId == null) return const _GradeForm();

    return ref
        .watch(gradesProvider)
        .when(
          loading: () => const Scaffold(body: LoadingIndicator()),
          error: (error, stack) => Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.cloud_off_outlined,
              title: "Couldn't load this grade",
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
                  title: 'Grade not found',
                  message: 'It may have been deleted.',
                  actionLabel: 'Go back',
                  onAction: () => context.pop(),
                ),
              );
            }
            return _GradeForm(initial: matches.first);
          },
        );
  }
}

class _GradeForm extends ConsumerStatefulWidget {
  const _GradeForm({this.initial});

  final GradeRecord? initial;

  @override
  ConsumerState<_GradeForm> createState() => _GradeFormState();
}

class _GradeFormState extends ConsumerState<_GradeForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _code;
  late final TextEditingController _points;

  late int _credits;
  late String _semester;
  late bool _included;
  late _GradeMode _mode;
  String? _label;

  bool _touched = false;
  bool _loading = false;
  String? _error;
  String? _gradeError;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final r = widget.initial;
    _name = TextEditingController(text: r?.courseName ?? '');
    _code = TextEditingController(text: r?.courseCode ?? '');
    _points = TextEditingController();
    _credits = r?.creditHours ?? 3;
    _semester = r?.semester ?? ref.read(selectedSemesterProvider);
    _included = r?.included ?? true;

    final scale = ref.read(gradingScaleProvider);
    if (r == null) {
      _mode = scale.hasLetters ? _GradeMode.letter : _GradeMode.points;
    } else if (r.customPoints != null) {
      _mode = _GradeMode.points;
      _points.text = formatPoints(r.customPoints!);
    } else if (r.gradeLabel != null) {
      _mode = _GradeMode.letter;
      _label = r.gradeLabel;
    } else {
      _mode = _GradeMode.none;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _points.dispose();
    super.dispose();
  }

  void _touch() {
    if (!_touched) setState(() => _touched = true);
  }

  Future<void> _pickSemester() async {
    final counts = <String, int>{};
    for (final g in ref.read(gradesProvider).value ?? const <GradeRecord>[]) {
      counts[g.semester] = (counts[g.semester] ?? 0) + 1;
    }
    final picked = await showSemesterSheet(
      context,
      selected: _semester,
      counts: counts,
    );
    if (picked != null && mounted) {
      setState(() {
        _semester = picked;
        _touched = true;
      });
    }
  }

  /// A number-only scale (percentage, out of 20, custom) has no letters, so a
  /// course saved with a letter is shown in "points" mode there.
  _GradeMode _effectiveMode(GradingScale scale) =>
      (_mode == _GradeMode.letter && !scale.hasLetters)
      ? _GradeMode.points
      : _mode;

  double? _parsePoints() =>
      double.tryParse(_points.text.trim().replaceAll(',', '.'));

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final scale = ref.read(gradingScaleProvider);
    final mode = _effectiveMode(scale);
    final valid = _formKey.currentState!.validate();

    String? gradeError;
    if (mode == _GradeMode.letter) {
      final label = _label;
      if (label == null || !scale.hasGrade(label)) {
        gradeError = "Choose a grade, or pick 'Not graded yet'.";
      }
    }
    setState(() => _gradeError = gradeError);
    if (!valid || gradeError != null) return;

    final uid = ref.read(authControllerProvider).user?.uid;
    if (uid == null) return;

    final initial = widget.initial;
    final record = GradeRecord(
      id: initial?.id ?? '',
      courseName: _name.text.trim(),
      courseCode: _code.text.trim(),
      courseId: initial?.courseId,
      creditHours: _credits,
      semester: _semester,
      gradeLabel: mode == _GradeMode.letter ? _label : null,
      customPoints: mode == _GradeMode.points ? _parsePoints() : null,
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
        SnackBar(content: Text(_isEditing ? 'Changes saved' : 'Grade added')),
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
      title: 'Remove this course?',
      message:
          '"${r.courseName}" will be removed from your GPA calculator. The course in your Courses tab is not affected.',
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
      router.go('/student/more/gpa');
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scale = ref.watch(gradingScaleProvider);
    final label = _label;
    final labelMissing = label != null && !scale.hasGrade(label);
    final mode = _effectiveMode(scale);

    return PopScope(
      canPop: !_touched,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final discard = await showConfirmDialog(
          context,
          title: 'Discard your changes?',
          message: 'This grade has not been saved.',
          confirmLabel: 'Discard',
          cancelLabel: 'Keep editing',
          destructive: true,
        );
        if (discard && context.mounted) context.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEditing ? 'Edit grade' : 'Add grade'),
          actions: [
            if (_isEditing)
              IconButton(
                tooltip: 'Remove course',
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
              label: _isEditing ? 'Save changes' : 'Save grade',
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
                          title: 'Course',
                          children: [
                            AppTextField(
                              label: 'Course name',
                              hint: 'e.g. Data Structures',
                              controller: _name,
                              prefixIcon: Icons.menu_book_outlined,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              maxLength: 100,
                              onChanged: (_) => _touch(),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Enter the course name.'
                                  : null,
                            ),
                            AppTextField(
                              label: 'Course code (optional)',
                              hint: 'e.g. CS201',
                              controller: _code,
                              prefixIcon: Icons.tag,
                              textCapitalization: TextCapitalization.characters,
                              textInputAction: TextInputAction.done,
                              maxLength: 20,
                              onChanged: (_) => _touch(),
                            ),
                            LabeledField(
                              label: 'Credit hours',
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final n in {
                                    1,
                                    2,
                                    3,
                                    4,
                                    5,
                                    6,
                                    _credits,
                                  }.toList()..sort())
                                    _CreditChip(
                                      value: n,
                                      selected: _credits == n,
                                      onTap: () => setState(() {
                                        _credits = n;
                                        _touched = true;
                                      }),
                                    ),
                                ],
                              ),
                            ),
                            PickerField(
                              label: 'Semester',
                              hint: 'Select semester',
                              icon: Icons.calendar_month_outlined,
                              value: _semester,
                              onTap: _pickSemester,
                            ),
                          ],
                        ),
                        FormSection(
                          title: 'Grade',
                          subtitle: scale.name,
                          children: [
                            ChoiceChipRow<_GradeMode>(
                              selected: mode,
                              onSelected: (v) => setState(() {
                                _mode = v;
                                _gradeError = null;
                                _touched = true;
                              }),
                              options: [
                                if (scale.hasLetters)
                                  const ChoiceOption(
                                    _GradeMode.letter,
                                    'Letter',
                                  ),
                                ChoiceOption(
                                  _GradeMode.points,
                                  scale.hasLetters
                                      ? 'Points'
                                      : (scale.unit == '%'
                                            ? 'Marks %'
                                            : 'Marks'),
                                ),
                                const ChoiceOption(
                                  _GradeMode.none,
                                  'Not graded yet',
                                ),
                              ],
                            ),
                            if (mode == _GradeMode.letter) ...[
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  for (final o in scale.options)
                                    GradeChip(
                                      option: o,
                                      maxPoints: scale.maxPoints,
                                      selected: o.label == _label,
                                      onTap: () => setState(() {
                                        _label = o.label;
                                        _gradeError = null;
                                        _touched = true;
                                      }),
                                    ),
                                ],
                              ),
                              if (labelMissing)
                                Text(
                                  'The grade "$label" is not in this scale. Choose a new one.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              if (_gradeError != null)
                                Text(
                                  _gradeError!,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.error,
                                  ),
                                ),
                            ] else if (mode == _GradeMode.points)
                              AppTextField(
                                label: scale.pointsLabel,
                                hint: scale.pointsHint,
                                helper:
                                    'Between 0 and ${formatMax(scale.maxPoints)} on this scale.',
                                controller: _points,
                                prefixIcon: Icons.numbers,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                onChanged: (_) => _touch(),
                                validator: (v) {
                                  final p = double.tryParse(
                                    (v ?? '').trim().replaceAll(',', '.'),
                                  );
                                  if (p == null) {
                                    return 'Enter the grade points as a number.';
                                  }
                                  if (p < 0 || p > scale.maxPoints) {
                                    return 'Must be between 0 and ${formatMax(scale.maxPoints)}.';
                                  }
                                  return null;
                                },
                              )
                            else
                              Text(
                                'This course will not be counted until you add a grade. It is never treated as zero.',
                                style: theme.textTheme.bodyMedium,
                              ),
                          ],
                        ),
                        FormSection(
                          title: 'Calculation',
                          children: [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'Count in GPA',
                                style: theme.textTheme.titleSmall,
                              ),
                              subtitle: Text(
                                'Turn this off for withdrawn, pass/fail or repeated courses.',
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

class _CreditChip extends StatelessWidget {
  const _CreditChip({
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final int value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: '$value credit hours',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 48,
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(alpha: 0.14)
                : scheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outline,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Text(
            '$value',
            style: theme.textTheme.labelLarge?.copyWith(
              color: selected ? scheme.primary : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
