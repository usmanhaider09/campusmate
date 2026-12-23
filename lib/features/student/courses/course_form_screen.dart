import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/timetable_conflicts.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/course.dart';
import '../../../data/repositories/course_repository.dart';
import '../../auth/auth_controller.dart';
import 'course_providers.dart';
import 'semester_sheet.dart';

/// Add a course (no [courseId]) or edit an existing one.
class CourseFormScreen extends ConsumerWidget {
  const CourseFormScreen({super.key, this.courseId});

  final String? courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (courseId == null) return const _CourseForm();

    return ref
        .watch(coursesProvider)
        .when(
          loading: () => const Scaffold(body: LoadingIndicator()),
          error: (error, stack) => Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.cloud_off_outlined,
              title: "Couldn't load this course",
              message: 'Check your connection and try again.',
            ),
          ),
          data: (list) {
            final matches = list.where((c) => c.id == courseId);
            if (matches.isEmpty) {
              return Scaffold(
                appBar: AppBar(),
                body: EmptyState(
                  icon: Icons.search_off,
                  title: 'Course not found',
                  message: 'It may have been deleted.',
                  actionLabel: 'Go back',
                  onAction: () => context.pop(),
                ),
              );
            }
            return _CourseForm(initial: matches.first);
          },
        );
  }
}

class _CourseForm extends ConsumerStatefulWidget {
  const _CourseForm({this.initial});

  final Course? initial;

  @override
  ConsumerState<_CourseForm> createState() => _CourseFormState();
}

class _CourseFormState extends ConsumerState<_CourseForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _code;
  late final TextEditingController _teacher;
  late final TextEditingController _room;
  final _scroll = ScrollController();

  late String _kind;
  late int _credits;
  late int _colorValue;
  late String _semester;
  late Set<int> _days;
  TimeOfDay? _start;
  TimeOfDay? _end;

  bool _loading = false;
  String? _error;
  String? _scheduleError;

  bool get _isEditing => widget.initial != null;
  bool get _isSelfStudy => _kind == Course.kindSelfStudy;

  @override
  void initState() {
    super.initState();
    final c = widget.initial;
    _name = TextEditingController(text: c?.name ?? '');
    _code = TextEditingController(text: c?.code ?? '');
    _teacher = TextEditingController(text: c?.teacher ?? '');
    _room = TextEditingController(text: c?.room ?? '');
    _kind = c?.kind ?? Course.kindUniversity;
    _credits = (c != null && c.creditHours >= 1) ? c.creditHours : 3;
    _colorValue = c?.colorValue ?? AppColors.courseColors.first.toARGB32();
    _semester = c?.semester ?? ref.read(selectedSemesterProvider);
    _days = {...?c?.days};
    _start = _parseTime(c?.startTime);
    _end = _parseTime(c?.endTime);

    for (final controller in [_name, _code, _teacher, _room]) {
      controller.addListener(_rebuild);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _teacher.dispose();
    _room.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  static TimeOfDay? _parseTime(String? value) {
    if (value == null) return null;
    final parts = value.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  static String? _fmt(TimeOfDay? t) => t == null
      ? null
      : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// True when the form differs from how it started (used to warn on back).
  bool get _isDirty {
    final c = widget.initial;
    if (c == null) {
      return _name.text.trim().isNotEmpty ||
          _code.text.trim().isNotEmpty ||
          _teacher.text.trim().isNotEmpty ||
          _room.text.trim().isNotEmpty ||
          _days.isNotEmpty ||
          _start != null ||
          _end != null ||
          _kind != Course.kindUniversity ||
          _credits != 3 ||
          _colorValue != AppColors.courseColors.first.toARGB32() ||
          _semester != ref.read(selectedSemesterProvider);
    }
    return _name.text.trim() != c.name ||
        _code.text.trim() != c.code ||
        _teacher.text.trim() != c.teacher ||
        _room.text.trim() != c.room ||
        _kind != c.kind ||
        (!_isSelfStudy && _credits != c.creditHours) ||
        _colorValue != c.colorValue ||
        _semester != c.semester ||
        !setEquals(_days, c.days.toSet()) ||
        _fmt(_start) != c.startTime ||
        _fmt(_end) != c.endTime;
  }

  List<Course> _allCourses() => switch (ref.read(coursesProvider)) {
    AsyncData(:final value) => value,
    _ => <Course>[],
  };

  Future<void> _pickSemester() async {
    final counts = <String, int>{};
    for (final c in _allCourses()) {
      counts[c.semester] = (counts[c.semester] ?? 0) + 1;
    }
    final picked = await showSemesterSheet(
      context,
      selected: _semester,
      counts: counts,
    );
    if (picked != null && mounted) setState(() => _semester = picked);
  }

  static int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

  /// "1 h 15 min" for the chosen times, or null when they are not valid yet.
  String? get _lengthLabel {
    if (_start == null || _end == null) return null;
    final total = _minutes(_end!) - _minutes(_start!);
    if (total <= 0) return null;
    final h = total ~/ 60;
    final m = total % 60;
    if (h == 0) return '$m min';
    if (m == 0) return '$h h';
    return '$h h $m min';
  }

  void _clearSchedule() {
    setState(() {
      _days.clear();
      _start = null;
      _end = null;
      _scheduleError = null;
    });
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _scrollToTop() {
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _pickTime({required bool isStart}) async {
    final initial =
        (isStart ? _start : _end) ??
        _start ??
        const TimeOfDay(hour: 9, minute: 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: isStart ? 'Class starts' : 'Class ends',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _scheduleError = null;
      if (isStart) {
        // Moving the start time moves the end time too, so the class
        // length stays the same (75 minutes when no length is set yet).
        var length = 75;
        if (_start != null && _end != null) {
          final old = _minutes(_end!) - _minutes(_start!);
          if (old > 0) length = old;
        }
        _start = picked;
        final endTotal = _minutes(picked) + length;
        if (endTotal < 24 * 60) {
          _end = TimeOfDay(hour: endTotal ~/ 60, minute: endTotal % 60);
        } else if (_minutes(picked) < 24 * 60 - 1) {
          _end = const TimeOfDay(hour: 23, minute: 59);
        } else {
          _end = null;
        }
      } else {
        _end = picked;
      }
    });
  }

  String? _validateSchedule() {
    final any = _days.isNotEmpty || _start != null || _end != null;
    if (!any) return null;
    if (_days.isEmpty) return 'Choose the days this class meets.';
    if (_start == null || _end == null) {
      return 'Set both a start and an end time.';
    }
    final s = _start!.hour * 60 + _start!.minute;
    final e = _end!.hour * 60 + _end!.minute;
    if (e <= s) return 'The end time must be after the start time.';
    return null;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final valid = _formKey.currentState!.validate();
    final scheduleError = _validateSchedule();
    setState(() => _scheduleError = scheduleError);
    if (!valid || scheduleError != null) {
      // The Save button is pinned at the bottom, so tell the user why
      // nothing happened even when the problem is scrolled out of view.
      _toast(scheduleError ?? 'Please fix the highlighted fields.');
      if (!valid) _scrollToTop();
      return;
    }

    final uid = ref.read(authControllerProvider).user?.uid;
    if (uid == null) return;

    final draft = Course(
      id: widget.initial?.id ?? '',
      name: _name.text.trim(),
      code: _code.text.trim(),
      teacher: _teacher.text.trim(),
      // A self-study course has no credit hours and is never graded.
      creditHours: _isSelfStudy ? 0 : _credits,
      colorValue: _colorValue,
      semester: _semester,
      days: (_days.toList()..sort()),
      startTime: _fmt(_start),
      endTime: _fmt(_end),
      room: _room.text.trim(),
      kind: _kind,
    );

    final conflicts = findScheduleConflicts(draft, _allCourses());
    if (conflicts.isNotEmpty) {
      final names = conflicts.map((c) => c.code.toUpperCase()).join(', ');
      final ok = await showConfirmDialog(
        context,
        title: 'Class times overlap',
        message:
            '${draft.code.toUpperCase()} meets at the same time as $names. Save it anyway?',
        confirmLabel: 'Save anyway',
        cancelLabel: 'Review times',
      );
      if (!ok || !mounted) return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(courseRepositoryProvider).save(uid, draft);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_isEditing ? 'Changes saved' : 'Course added')),
      );
      context.pop();
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
      // The error banner is at the top of the page, so also show it here.
      _toast(e.message);
      _scrollToTop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not save this course. ($e)';
      });
      _toast('Could not save this course. Please try again.');
      _scrollToTop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: !_isDirty,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final discard = await showConfirmDialog(
          context,
          title: 'Discard your changes?',
          message: 'Your edits to this course will not be saved.',
          confirmLabel: 'Discard',
          cancelLabel: 'Keep editing',
          destructive: true,
        );
        if (discard && context.mounted) context.pop();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_isEditing ? 'Edit course' : 'Add course')),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.md - 4,
            ),
            child: AppButton(
              label: _isEditing ? 'Save changes' : 'Save course',
              isLoading: _loading,
              onPressed: _save,
            ),
          ),
        ),
        body: SingleChildScrollView(
          controller: _scroll,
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
                        _section(
                          context,
                          title: 'Course details',
                          children: [
                            _labeled(
                              context,
                              'Course type',
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      _PickChip(
                                        label: 'University course',
                                        selected: !_isSelfStudy,
                                        onTap: () => setState(
                                          () => _kind = Course.kindUniversity,
                                        ),
                                      ),
                                      _PickChip(
                                        label: 'Self-study',
                                        selected: _isSelfStudy,
                                        onTap: () => setState(
                                          () => _kind = Course.kindSelfStudy,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (_isSelfStudy) ...[
                                    const SizedBox(height: AppSpacing.sm),
                                    Text(
                                      'For YouTube, Coursera or any course outside your university. It has no credit hours and is never counted in your GPA.',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            AppTextField(
                              label: 'Course name',
                              hint: _isSelfStudy
                                  ? 'e.g. Python for Everybody'
                                  : 'e.g. Data Structures',
                              controller: _name,
                              prefixIcon: Icons.menu_book_outlined,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              maxLength: 80,
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Enter the course name.'
                                  : null,
                            ),
                            AppTextField(
                              label: _isSelfStudy
                                  ? 'Short code'
                                  : 'Course code',
                              hint: _isSelfStudy ? 'e.g. PY-1' : 'e.g. CS201',
                              controller: _code,
                              prefixIcon: Icons.tag,
                              textCapitalization: TextCapitalization.characters,
                              textInputAction: TextInputAction.next,
                              maxLength: 20,
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Enter the course code.'
                                  : null,
                            ),
                            if (!_isSelfStudy)
                              _labeled(
                                context,
                                'Credit hours',
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final n in const [1, 2, 3, 4, 5, 6])
                                      _PickChip(
                                        label: '$n',
                                        selected: _credits == n,
                                        onTap: () =>
                                            setState(() => _credits = n),
                                      ),
                                  ],
                                ),
                              ),
                            AppTextField(
                              label: _isSelfStudy
                                  ? 'Teacher or platform (optional)'
                                  : 'Teacher (optional)',
                              hint: _isSelfStudy
                                  ? 'e.g. Coursera, YouTube'
                                  : "Teacher's full name",
                              controller: _teacher,
                              prefixIcon: Icons.person_outline,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.done,
                              maxLength: 60,
                            ),
                            _labeled(
                              context,
                              'Semester',
                              InkWell(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                                onTap: _pickSemester,
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    prefixIcon: Icon(
                                      Icons.calendar_month_outlined,
                                    ),
                                    suffixIcon: Icon(Icons.expand_more),
                                  ),
                                  child: Text(
                                    _semester,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ),
                              ),
                            ),
                            _labeled(
                              context,
                              'Course colour',
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  for (final color in AppColors.courseColors)
                                    _ColorDot(
                                      color: color,
                                      selected: _colorValue == color.toARGB32(),
                                      onTap: () => setState(
                                        () => _colorValue = color.toARGB32(),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        _section(
                          context,
                          title: 'Class schedule (optional)',
                          subtitle: 'Your timetable is built from these times.',
                          trailing:
                              (_days.isNotEmpty ||
                                  _start != null ||
                                  _end != null)
                              ? TextButton.icon(
                                  onPressed: _clearSchedule,
                                  icon: const Icon(
                                    Icons.event_busy_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Clear schedule'),
                                )
                              : null,
                          children: [
                            _labeled(
                              context,
                              'Days',
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (var i = 0; i < 7; i++)
                                    _PickChip(
                                      label: Course.dayShort[i],
                                      selected: _days.contains(i + 1),
                                      onTap: () => setState(() {
                                        _scheduleError = null;
                                        if (!_days.add(i + 1)) {
                                          _days.remove(i + 1);
                                        }
                                      }),
                                    ),
                                ],
                              ),
                            ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _TimeField(
                                    label: 'Starts',
                                    value: _fmt(_start),
                                    onTap: () => _pickTime(isStart: true),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md - 4),
                                Expanded(
                                  child: _TimeField(
                                    label: 'Ends',
                                    value: _fmt(_end),
                                    onTap: () => _pickTime(isStart: false),
                                  ),
                                ),
                              ],
                            ),
                            if (_lengthLabel != null)
                              Text(
                                'Class length: $_lengthLabel. Changing the start time keeps this length.',
                                style: theme.textTheme.bodySmall,
                              ),
                            if (_scheduleError != null)
                              Text(
                                _scheduleError!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            AppTextField(
                              label: 'Room / location (optional)',
                              hint: 'e.g. B 204',
                              controller: _room,
                              prefixIcon: Icons.meeting_room_outlined,
                              textInputAction: TextInputAction.done,
                              maxLength: 40,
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

  Widget _section(
    BuildContext context, {
    required String title,
    String? subtitle,
    Widget? trailing,
    required List<Widget> children,
  }) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md + 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
              ?trailing,
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: AppSpacing.md),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            children[i],
          ],
        ],
      ),
    );
  }

  Widget _labeled(BuildContext context, String label, Widget child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: AppSpacing.sm),
        child,
      ],
    );
  }
}

class _PickChip extends StatelessWidget {
  const _PickChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.14)
                  : scheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(
                color: selected ? scheme.primary : scheme.outline,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: selected ? scheme.primary : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Course colour',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? color : Colors.transparent,
              width: 2,
            ),
          ),
          child: Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: selected
                ? const Icon(Icons.check, color: Colors.white, size: 18)
                : null,
          ),
        ),
      ),
    );
  }
}

class _TimeField extends StatelessWidget {
  const _TimeField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelLarge),
        const SizedBox(height: AppSpacing.sm - 2),
        InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: InputDecorator(
            isEmpty: value == null,
            decoration: const InputDecoration(
              hintText: 'Select',
              prefixIcon: Icon(Icons.schedule),
            ),
            child: value == null
                ? null
                : Text(value!, style: theme.textTheme.bodyMedium),
          ),
        ),
      ],
    );
  }
}
