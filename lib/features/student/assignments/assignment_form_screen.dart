import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/assignment.dart';
import '../../../data/models/course.dart';
import '../../../data/repositories/assignment_repository.dart';
import '../../../services/notifications/notification_service.dart';
import '../../auth/auth_controller.dart';
import '../courses/course_providers.dart';
import 'assignment_actions.dart';
import 'assignment_providers.dart';
import 'course_picker_sheet.dart';

enum _ReminderMode { none, hour, day, threeDays, custom }

Duration? _offsetFor(_ReminderMode mode) => switch (mode) {
  _ReminderMode.hour => const Duration(hours: 1),
  _ReminderMode.day => const Duration(days: 1),
  _ReminderMode.threeDays => const Duration(days: 3),
  _ => null,
};

/// Add an assignment (no [assignmentId]) or edit an existing one.
class AssignmentFormScreen extends ConsumerWidget {
  const AssignmentFormScreen({
    super.key,
    this.assignmentId,
    this.initialCourseId,
  });

  final String? assignmentId;
  final String? initialCourseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (assignmentId == null) {
      return _AssignmentForm(initialCourseId: initialCourseId);
    }

    return ref
        .watch(assignmentsProvider)
        .when(
          loading: () => const Scaffold(body: LoadingIndicator()),
          error: (error, stack) => Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.cloud_off_outlined,
              title: "Couldn't load this assignment",
              message: 'Check your connection and try again.',
            ),
          ),
          data: (list) {
            final matches = list.where((a) => a.id == assignmentId);
            if (matches.isEmpty) {
              return Scaffold(
                appBar: AppBar(),
                body: EmptyState(
                  icon: Icons.search_off,
                  title: 'Assignment not found',
                  message: 'It may have been deleted.',
                  actionLabel: 'Go back',
                  onAction: () => context.pop(),
                ),
              );
            }
            return _AssignmentForm(initial: matches.first);
          },
        );
  }
}

class _AssignmentForm extends ConsumerStatefulWidget {
  const _AssignmentForm({this.initial, this.initialCourseId});

  final Assignment? initial;
  final String? initialCourseId;

  @override
  ConsumerState<_AssignmentForm> createState() => _AssignmentFormState();
}

class _AssignmentFormState extends ConsumerState<_AssignmentForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _description;

  String? _courseId;
  DateTime? _dueDate;
  late TimeOfDay _dueTime;
  late AssignmentPriority _priority;
  late _ReminderMode _mode;
  DateTime? _customReminder;
  late bool _completed;

  bool _touched = false;
  bool _loading = false;
  String? _error;
  String? _courseError;
  String? _dueError;
  String? _reminderError;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final a = widget.initial;
    _title = TextEditingController(text: a?.title ?? '');
    _description = TextEditingController(text: a?.description ?? '');
    _courseId = a?.courseId ?? widget.initialCourseId;

    final due = a?.dueAt;
    _dueDate = due == null ? null : DateTime(due.year, due.month, due.day);
    _dueTime = due == null
        ? const TimeOfDay(hour: 23, minute: 59)
        : TimeOfDay(hour: due.hour, minute: due.minute);

    _priority = a?.priority ?? AssignmentPriority.medium;
    _completed = a?.isCompleted ?? false;

    final reminder = a?.reminderAt;
    if (a == null) {
      _mode = _ReminderMode.day;
    } else if (reminder == null) {
      _mode = _ReminderMode.none;
    } else {
      final offset = a.dueAt.difference(reminder);
      _mode = offset == const Duration(hours: 1)
          ? _ReminderMode.hour
          : offset == const Duration(days: 1)
          ? _ReminderMode.day
          : offset == const Duration(days: 3)
          ? _ReminderMode.threeDays
          : _ReminderMode.custom;
      if (_mode == _ReminderMode.custom) _customReminder = reminder;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _touch() {
    if (!_touched) setState(() => _touched = true);
  }

  DateTime? get _dueAt {
    final d = _dueDate;
    if (d == null) return null;
    return DateTime(d.year, d.month, d.day, _dueTime.hour, _dueTime.minute);
  }

  DateTime? get _reminderAt {
    if (_mode == _ReminderMode.none) return null;
    if (_mode == _ReminderMode.custom) return _customReminder;
    final due = _dueAt;
    final offset = _offsetFor(_mode);
    if (due == null || offset == null) return null;
    return due.subtract(offset);
  }

  List<Course> get _courses =>
      ref.read(coursesProvider).value ?? const <Course>[];

  Course? _findCourse(List<Course> courses) {
    for (final c in courses) {
      if (c.id == _courseId) return c;
    }
    return null;
  }

  Future<void> _pickCourse() async {
    final pick = await showCoursePickerSheet(
      context,
      courses: _courses,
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
    final now = DateTime.now();
    final base = DateTime(now.year - 1);
    final current = _dueDate;
    final first = (current != null && current.isBefore(base)) ? current : base;
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime(now.year, now.month, now.day),
      firstDate: first,
      lastDate: DateTime(now.year + 3, 12, 31),
      helpText: 'Due date',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dueDate = DateTime(picked.year, picked.month, picked.day);
      _dueError = null;
      _reminderError = null;
      _touched = true;
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _dueTime,
      helpText: 'Due time',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dueTime = picked;
      _reminderError = null;
      _touched = true;
    });
  }

  Future<void> _pickCustomReminder() async {
    final due = _dueAt;
    final messenger = ScaffoldMessenger.of(context);
    if (due == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Choose the due date first.')),
      );
      return;
    }
    final now = DateTime.now();
    if (!due.isAfter(now)) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Pick a due date in the future to set a reminder.'),
        ),
      );
      return;
    }

    final today = DateTime(now.year, now.month, now.day);
    final lastDay = DateTime(due.year, due.month, due.day);
    var initial = DateTime(
      due.year,
      due.month,
      due.day,
    ).subtract(const Duration(days: 1));
    final existing = _customReminder;
    if (existing != null) {
      initial = DateTime(existing.year, existing.month, existing.day);
    }
    if (initial.isBefore(today)) initial = today;
    if (initial.isAfter(lastDay)) initial = lastDay;

    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: lastDay,
      helpText: 'Reminder date',
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: existing == null
          ? const TimeOfDay(hour: 9, minute: 0)
          : TimeOfDay(hour: existing.hour, minute: existing.minute),
      helpText: 'Reminder time',
    );
    if (time == null || !mounted) return;

    setState(() {
      _customReminder = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      _mode = _ReminderMode.custom;
      _reminderError = null;
      _touched = true;
    });
  }

  String? _validateReminder(DateTime? due) {
    if (_mode == _ReminderMode.none || _completed || due == null) return null;
    final r = _reminderAt;
    if (r == null) return 'Choose a reminder date and time.';
    if (!r.isBefore(due)) return 'The reminder must be before the due time.';
    if (!r.isAfter(DateTime.now())) {
      return 'That reminder time has already passed. Choose a shorter notice, a custom time, or no reminder.';
    }
    return null;
  }

  int _newNotificationId() =>
      DateTime.now().microsecondsSinceEpoch & 0x7FFFFFFF;

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final valid = _formKey.currentState!.validate();
    final due = _dueAt;
    setState(() {
      _courseError = _courseId == null
          ? 'Choose the course for this assignment.'
          : null;
      _dueError = _dueDate == null ? 'Choose a due date.' : null;
      _reminderError = _validateReminder(due);
    });
    if (!valid || _courseId == null || due == null || _reminderError != null) {
      return;
    }

    final course = _findCourse(_courses);
    if (course == null) {
      setState(
        () => _courseError = 'That course no longer exists. Choose another.',
      );
      return;
    }

    final uid = ref.read(authControllerProvider).user?.uid;
    if (uid == null) return;

    final initial = widget.initial;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final reminder = _completed ? null : _reminderAt;

    final draft = Assignment(
      id: initial?.id ?? '',
      courseId: course.id,
      title: _title.text.trim(),
      description: _description.text.trim(),
      dueAt: due,
      priority: _priority,
      isCompleted: _completed,
      completedAt: _completed ? (initial?.completedAt ?? DateTime.now()) : null,
      reminderAt: reminder,
      notificationId: initial?.notificationId ?? _newNotificationId(),
    );

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final saved = await ref
          .read(assignmentRepositoryProvider)
          .save(uid, draft);
      final result = await syncAssignmentReminder(
        saved,
        courseCode: course.code.toUpperCase(),
      );

      var message = _isEditing ? 'Changes saved' : 'Assignment added';
      if (reminder != null) {
        switch (result) {
          case ReminderResult.scheduled:
            message += ' · reminder set';
          case ReminderResult.permissionDenied:
            message = 'Saved. Notifications are off, so the reminder will not ring. Turn them on in your phone settings.';
          case ReminderResult.unsupported:
            message = 'Saved. Device reminders only work on Android and iOS.';
          case ReminderResult.failed:
            message = 'Saved, but the reminder could not be scheduled.';
          case ReminderResult.notRequested:
            break;
        }
      }
      messenger.showSnackBar(SnackBar(content: Text(message)));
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
    final a = widget.initial;
    if (a == null) return;
    final router = GoRouter.of(context);
    final deleted = await deleteAssignmentWithConfirm(context, a);
    if (deleted) router.go('/student/assignments');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final courses = ref.watch(coursesProvider).value ?? const <Course>[];
    final course = _findCourse(courses);
    final due = _dueAt;

    return PopScope(
      canPop: !_touched,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final discard = await showConfirmDialog(
          context,
          title: 'Discard your changes?',
          message: 'Your edits to this assignment will not be saved.',
          confirmLabel: 'Discard',
          cancelLabel: 'Keep editing',
          destructive: true,
        );
        if (discard && context.mounted) context.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEditing ? 'Edit assignment' : 'Add assignment'),
          actions: [
            if (_isEditing)
              IconButton(
                tooltip: 'Delete assignment',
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
              label: _isEditing ? 'Save changes' : 'Save assignment',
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
                          title: 'Assignment',
                          children: [
                            AppTextField(
                              label: 'Title',
                              hint: 'What do you need to work on?',
                              controller: _title,
                              prefixIcon: Icons.edit_note_rounded,
                              textCapitalization: TextCapitalization.sentences,
                              textInputAction: TextInputAction.next,
                              maxLength: 120,
                              onChanged: (_) => _touch(),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Enter a title for this assignment.'
                                  : null,
                            ),
                            if (courses.isEmpty)
                              _NoCourseNotice(
                                onAdd: () =>
                                    context.push('/student/courses/new'),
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
                          ],
                        ),
                        FormSection(
                          title: 'Deadline',
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: PickerField(
                                    label: 'Due date',
                                    hint: 'Select date',
                                    icon: Icons.event_outlined,
                                    value: _dueDate == null
                                        ? null
                                        : formatShortDate(_dueDate!),
                                    errorText: _dueError,
                                    onTap: _pickDate,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md - 4),
                                Expanded(
                                  flex: 2,
                                  child: PickerField(
                                    label: 'Time',
                                    hint: 'Time',
                                    icon: Icons.schedule,
                                    value: formatTime(
                                      DateTime(
                                        2000,
                                        1,
                                        1,
                                        _dueTime.hour,
                                        _dueTime.minute,
                                      ),
                                    ),
                                    onTap: _pickTime,
                                  ),
                                ),
                              ],
                            ),
                            LabeledField(
                              label: 'Priority',
                              child: ChoiceChipRow<AssignmentPriority>(
                                selected: _priority,
                                onSelected: (v) => setState(() {
                                  _priority = v;
                                  _touched = true;
                                }),
                                options: const [
                                  ChoiceOption(AssignmentPriority.low, 'Low'),
                                  ChoiceOption(
                                    AssignmentPriority.medium,
                                    'Medium',
                                  ),
                                  ChoiceOption(AssignmentPriority.high, 'High'),
                                ],
                              ),
                            ),
                          ],
                        ),
                        FormSection(
                          title: 'Reminder',
                          subtitle: 'A notification on this device before the deadline.',
                          children: [
                            LabeledField(
                              label: 'Remind me',
                              errorText: _reminderError,
                              child: ChoiceChipRow<_ReminderMode>(
                                selected: _mode,
                                onSelected: (v) {
                                  if (v == _ReminderMode.custom) {
                                    _pickCustomReminder();
                                    return;
                                  }
                                  setState(() {
                                    _mode = v;
                                    _reminderError = null;
                                    _touched = true;
                                  });
                                },
                                options: const [
                                  ChoiceOption(_ReminderMode.none, 'None'),
                                  ChoiceOption(
                                    _ReminderMode.hour,
                                    '1 hour before',
                                  ),
                                  ChoiceOption(
                                    _ReminderMode.day,
                                    '1 day before',
                                  ),
                                  ChoiceOption(
                                    _ReminderMode.threeDays,
                                    '3 days before',
                                  ),
                                  ChoiceOption(_ReminderMode.custom, 'Custom'),
                                ],
                              ),
                            ),
                            if (_mode == _ReminderMode.custom &&
                                _customReminder != null)
                              Text(
                                'Reminder on ${formatShortDate(_customReminder!)} at ${formatTime(_customReminder!)}',
                                style: theme.textTheme.bodyMedium,
                              )
                            else if (_mode != _ReminderMode.none &&
                                _mode != _ReminderMode.custom &&
                                due != null &&
                                _reminderAt != null)
                              Text(
                                'Reminder on ${formatShortDate(_reminderAt!)} at ${formatTime(_reminderAt!)}',
                                style: theme.textTheme.bodyMedium,
                              ),
                          ],
                        ),
                        FormSection(
                          title: 'Notes',
                          children: [
                            AppTextField(
                              label: 'Description (optional)',
                              hint: 'Requirements, notes or a submission link…',
                              controller: _description,
                              maxLines: 4,
                              maxLength: 2000,
                              keyboardType: TextInputType.multiline,
                              textCapitalization: TextCapitalization.sentences,
                              onChanged: (_) => _touch(),
                            ),
                            if (_isEditing)
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  'Mark as completed',
                                  style: theme.textTheme.titleSmall,
                                ),
                                subtitle: Text(
                                  "This only updates your planner. It doesn't submit work to your university.",
                                  style: theme.textTheme.bodySmall,
                                ),
                                value: _completed,
                                onChanged: (v) => setState(() {
                                  _completed = v;
                                  _reminderError = null;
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

class _NoCourseNotice extends StatelessWidget {
  const _NoCourseNotice({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ErrorBanner(
          message: 'You need a course before adding an assignment. Add your first course, then come back.',
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: 'Add a course',
          icon: Icons.add,
          variant: AppButtonVariant.secondary,
          expand: false,
          onPressed: onAdd,
        ),
        Text('', style: theme.textTheme.bodySmall),
      ],
    );
  }
}
