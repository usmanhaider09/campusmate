import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/attendance_calculator.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/course.dart';
import '../../../data/repositories/attendance_repository.dart';
import '../../auth/auth_controller.dart';
import '../assignments/course_picker_sheet.dart';
import '../courses/course_providers.dart';
import 'attendance_providers.dart';
import 'attendance_widgets.dart';

/// Record attendance for one class (no [recordId]) or edit an existing record.
class AttendanceFormScreen extends ConsumerWidget {
  const AttendanceFormScreen({super.key, this.recordId, this.initialCourseId});

  final String? recordId;
  final String? initialCourseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (recordId == null) {
      return _AttendanceForm(initialCourseId: initialCourseId);
    }

    return ref
        .watch(attendanceProvider)
        .when(
          loading: () => const Scaffold(body: LoadingIndicator()),
          error: (error, stack) => Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.cloud_off_outlined,
              title: "Couldn't load this record",
              message: 'Check your connection and try again.',
            ),
          ),
          data: (list) {
            final matches = list.where((r) => r.id == recordId);
            if (matches.isEmpty) {
              return Scaffold(
                appBar: AppBar(),
                body: EmptyState(
                  icon: Icons.search_off,
                  title: 'Record not found',
                  message: 'It may have been deleted.',
                  actionLabel: 'Go back',
                  onAction: () => context.pop(),
                ),
              );
            }
            return _AttendanceForm(initial: matches.first);
          },
        );
  }
}

class _AttendanceForm extends ConsumerStatefulWidget {
  const _AttendanceForm({this.initial, this.initialCourseId});

  final AttendanceRecord? initial;
  final String? initialCourseId;

  @override
  ConsumerState<_AttendanceForm> createState() => _AttendanceFormState();
}

class _AttendanceFormState extends ConsumerState<_AttendanceForm> {
  late final TextEditingController _note;
  String? _courseId;
  late DateTime _date;
  late AttendanceStatus _status;

  bool _touched = false;
  bool _loading = false;
  String? _error;
  String? _courseError;

  bool get _isEditing => widget.initial != null;

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    final r = widget.initial;
    _note = TextEditingController(text: r?.note ?? '');
    _courseId = r?.courseId ?? widget.initialCourseId;
    _date = r?.date ?? _today();
    _status = r?.status ?? AttendanceStatus.attended;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  List<Course> get _allCourses =>
      ref.read(coursesProvider).value ?? const <Course>[];

  Course? _findCourse(List<Course> courses) {
    for (final c in courses) {
      if (c.id == _courseId) return c;
    }
    return null;
  }

  Future<void> _pickCourse() async {
    final semester = ref.read(selectedSemesterProvider);
    final inSemester = _allCourses
        .where((c) => c.semester == semester)
        .toList();
    final pick = await showCoursePickerSheet(
      context,
      courses: inSemester.isEmpty ? _allCourses : inSemester,
      selectedId: _courseId,
    );
    final id = pick?.id;
    if (id != null && mounted) {
      setState(() {
        _courseId = id;
        _courseError = null;
        _touched = true;
      });
    }
  }

  Future<void> _pickDate() async {
    final today = _today();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(today) ? today : _date,
      firstDate: DateTime(today.year - 1),
      lastDate: today,
      helpText: 'Class date',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = DateTime(picked.year, picked.month, picked.day);
      _touched = true;
    });
  }

  AttendanceRecord _candidate(Course course) => AttendanceRecord(
    id: AttendanceRecord.makeId(course.id, _date),
    courseId: course.id,
    date: _date,
    status: _status,
    note: _note.text.trim(),
  );

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final course = _findCourse(_allCourses);
    if (course == null) {
      setState(() => _courseError = 'Choose the course for this class.');
      return;
    }
    final uid = ref.read(authControllerProvider).user?.uid;
    if (uid == null) return;

    final records = ref.read(attendanceProvider).value ?? const [];
    final threshold = ref.read(attendanceThresholdProvider);
    final candidate = _candidate(course);

    AttendanceRecord? existing;
    for (final r in records) {
      if (r.id == candidate.id) existing = r;
    }

    // A record for this course and date already exists.
    if (!_isEditing && existing != null) {
      final replace = await showConfirmDialog(
        context,
        title: 'Already recorded',
        message:
            '${course.code.toUpperCase()} on ${formatShortDate(_date)} is already marked as ${existing.status.label}. Replace it with ${_status.label}?',
        confirmLabel: 'Replace',
        cancelLabel: 'Keep existing',
      );
      if (!replace || !mounted) return;
    }

    // Warn when this change drops the course below the minimum.
    final forCourse = records.where((r) => r.courseId == course.id).toList();
    final before = AttendanceSummary.fromRecords(forCourse, threshold);
    final after = AttendanceSummary.fromRecords([
      ...forCourse.where((r) => r.id != candidate.id),
      candidate,
    ], threshold);
    if (before.level != AttendanceLevel.critical &&
        after.level == AttendanceLevel.critical) {
      if (!mounted) return;
      final ok = await showConfirmDialog(
        context,
        title: 'Drops below $threshold%',
        message:
            'This puts ${course.code.toUpperCase()} at ${formatPercent(after.percentage)}, below your $threshold% minimum. Save anyway?',
        confirmLabel: 'Save anyway',
        cancelLabel: 'Review',
        destructive: true,
      );
      if (!ok || !mounted) return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(attendanceRepositoryProvider)
          .save(uid, candidate, isNew: existing == null);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Saved · ${course.code.toUpperCase()} is now at ${formatPercent(after.percentage)}',
          ),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final courses = ref.watch(coursesProvider).value ?? const <Course>[];
    final records = ref.watch(attendanceProvider).value ?? const [];
    final threshold = ref.watch(attendanceThresholdProvider);
    final course = _findCourse(courses);

    AttendanceSummary? before;
    AttendanceSummary? after;
    if (course != null) {
      final candidate = _candidate(course);
      final forCourse = records.where((r) => r.courseId == course.id).toList();
      before = AttendanceSummary.fromRecords(forCourse, threshold);
      after = AttendanceSummary.fromRecords([
        ...forCourse.where((r) => r.id != candidate.id),
        candidate,
      ], threshold);
    }

    return PopScope(
      canPop: !_touched,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final discard = await showConfirmDialog(
          context,
          title: 'Discard your changes?',
          message: 'This attendance entry has not been saved.',
          confirmLabel: 'Discard',
          cancelLabel: 'Keep editing',
          destructive: true,
        );
        if (discard && context.mounted) context.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEditing ? 'Edit attendance' : 'Record attendance'),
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
              label: _isEditing ? 'Save changes' : 'Save attendance',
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
                        title: 'Class',
                        children: [
                          if (courses.isEmpty)
                            const ErrorBanner(
                              message: 'Add a course first, then you can record its classes.',
                            )
                          else if (_isEditing)
                            _FixedInfo(
                              icon: Icons.menu_book_outlined,
                              label: 'Course',
                              value: course == null
                                  ? 'Unknown course'
                                  : '${course.code.toUpperCase()} · ${course.name}',
                            )
                          else
                            PickerField(
                              label: 'Course',
                              hint: 'Select a course',
                              icon: Icons.menu_book_outlined,
                              value: course == null
                                  ? null
                                  : '${course.code.toUpperCase()} · ${course.name}',
                              errorText: _courseError,
                              onTap: _pickCourse,
                            ),
                          if (_isEditing)
                            _FixedInfo(
                              icon: Icons.event_outlined,
                              label: 'Class date',
                              value: formatFullDate(_date),
                            )
                          else
                            PickerField(
                              label: 'Class date',
                              hint: 'Select date',
                              icon: Icons.event_outlined,
                              value: formatFullDate(_date),
                              onTap: _pickDate,
                            ),
                          if (course != null)
                            _ScheduleNote(course: course, date: _date),
                        ],
                      ),
                      FormSection(
                        title: 'Status',
                        children: [
                          for (final s in AttendanceStatus.values)
                            _StatusOption(
                              status: s,
                              selected: _status == s,
                              onTap: () => setState(() {
                                _status = s;
                                _touched = true;
                              }),
                            ),
                        ],
                      ),
                      if (before != null && after != null)
                        _ImpactCard(
                          before: before,
                          after: after,
                          cancelled: _status == AttendanceStatus.cancelled,
                        ),
                      FormSection(
                        title: 'Notes',
                        children: [
                          AppTextField(
                            label: 'Notes (optional)',
                            hint: 'e.g. Quiz announced, lab session…',
                            controller: _note,
                            maxLines: 3,
                            maxLength: 300,
                            keyboardType: TextInputType.multiline,
                            textCapitalization: TextCapitalization.sentences,
                            onChanged: (_) {
                              if (!_touched) setState(() => _touched = true);
                            },
                          ),
                          Text(
                            'Cancelled classes are excluded from your attendance.',
                            style: theme.textTheme.bodySmall,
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
    );
  }
}

class _FixedInfo extends StatelessWidget {
  const _FixedInfo({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(child: Text(value, style: theme.textTheme.titleSmall)),
          ],
        ),
      ],
    );
  }
}

class _ScheduleNote extends StatelessWidget {
  const _ScheduleNote({required this.course, required this.date});

  final Course course;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    if (!course.hasSchedule) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final scheduled = course.days.contains(date.weekday);

    final text = scheduled
        ? 'Scheduled class · ${course.timeLabel}${course.room.isEmpty ? '' : ' · ${course.room}'}'
        : 'No class is scheduled on this day. You can still record it.';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: (scheduled ? scheme.primary : scheme.onSurfaceVariant)
            .withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(
            scheduled ? Icons.event_available : Icons.info_outline,
            size: 20,
            color: scheduled ? scheme.primary : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _StatusOption extends StatelessWidget {
  const _StatusOption({
    required this.status,
    required this.selected,
    required this.onTap,
  });

  final AttendanceStatus status;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final (icon, description, level) = switch (status) {
      AttendanceStatus.attended => (
        Icons.check_circle_rounded,
        'You were present for this class.',
        AttendanceLevel.safe,
      ),
      AttendanceStatus.missed => (
        Icons.cancel_rounded,
        'You did not attend this class.',
        AttendanceLevel.critical,
      ),
      AttendanceStatus.cancelled => (
        Icons.remove_circle_rounded,
        'The class did not take place. It is not counted.',
        AttendanceLevel.noData,
      ),
    };
    final color = levelColor(context, level);

    return Semantics(
      button: true,
      selected: selected,
      label: '${status.label}. $description',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.12) : scheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.md + 2),
            border: Border.all(
              color: selected ? color : scheme.outline,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: selected ? color : scheme.onSurfaceVariant),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(status.label, style: theme.textTheme.titleSmall),
                    Text(description, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: selected ? 1 : 0,
                child: Icon(Icons.check, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImpactCard extends StatelessWidget {
  const _ImpactCard({
    required this.before,
    required this.after,
    required this.cancelled,
  });

  final AttendanceSummary before;
  final AttendanceSummary after;
  final bool cancelled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = levelColor(context, after.level);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('After saving', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md - 4),
          Row(
            children: [
              Text(
                formatPercent(before.percentage),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: Icon(Icons.arrow_forward_rounded, size: 20),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: Text(
                  formatPercent(after.percentage),
                  key: ValueKey(after.percentage),
                  style: theme.textTheme.titleLarge?.copyWith(color: color),
                ),
              ),
              const Spacer(),
              LevelBadge(level: after.level),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            cancelled
                ? 'Cancelled classes do not change your attendance.'
                : after.message,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
