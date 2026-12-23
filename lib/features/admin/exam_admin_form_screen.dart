import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/time_format.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/exam.dart';
import '../../data/models/master_course.dart';
import '../../data/repositories/exam_repository.dart';
import '../auth/auth_controller.dart';
import '../shared/exam_providers.dart';
import 'admin_providers.dart';

/// Add a new exam to the schedule, or change an existing one.
class ExamAdminFormScreen extends ConsumerStatefulWidget {
  const ExamAdminFormScreen({super.key, this.examId});

  final String? examId;

  @override
  ConsumerState<ExamAdminFormScreen> createState() =>
      _ExamAdminFormScreenState();
}

class _ExamAdminFormScreenState extends ConsumerState<ExamAdminFormScreen> {
  static const _kinds = ['Midterm', 'Final', 'Quiz', 'Practical', 'Viva'];
  static const _durations = [30, 60, 90, 120, 180];

  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController(text: 'Midterm');
  final _room = TextEditingController();
  final _note = TextEditingController();

  String? _courseId;
  String _courseCode = '';
  String _courseName = '';
  DateTime? _date;
  TimeOfDay? _time;
  int _duration = 120;

  bool _loading = false;
  bool _prefilled = false;
  bool _submitted = false;
  String? _error;

  bool get _isEditing => widget.examId != null;

  @override
  void dispose() {
    _title.dispose();
    _room.dispose();
    _note.dispose();
    super.dispose();
  }

  void _prefill(Exam e) {
    _courseId = e.courseId;
    _courseCode = e.courseCode;
    _courseName = e.courseName;
    _title.text = e.title;
    _room.text = e.room;
    _note.text = e.note;
    _date = DateTime(e.startsAt.year, e.startsAt.month, e.startsAt.day);
    _time = TimeOfDay(hour: e.startsAt.hour, minute: e.startsAt.minute);
    _duration = e.durationMinutes;
  }

  String _durationLabel(int m) => m % 60 == 0
      ? '${m ~/ 60} h'
      : (m > 60 ? '${m ~/ 60} h ${m % 60} min' : '$m min');

  Future<void> _pickCourse(List<MasterCourse> courses) async {
    final picked = await showModalBottomSheet<MasterCourse>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.7,
          ),
          child: courses.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: Text('Create a course first, then schedule its exam.'),
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final c in courses)
                      ListTile(
                        title: Text('${c.code.toUpperCase()} · ${c.name}'),
                        subtitle: Text(
                          [
                            c.department,
                            c.semester,
                          ].where((e) => e.trim().isNotEmpty).join(' · '),
                        ),
                        onTap: () => Navigator.of(sheetContext).pop(c),
                      ),
                  ],
                ),
        ),
      ),
    );
    if (picked == null) return;
    setState(() {
      _courseId = picked.id;
      _courseCode = picked.code;
      _courseName = picked.name;
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 3),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _submitted = true);
    final valid = _formKey.currentState!.validate();
    if (!valid || _courseId == null || _date == null || _time == null) return;

    final universityId = ref.read(authControllerProvider).user?.universityId;
    if (universityId == null) {
      setState(() => _error = 'Your account is not linked to a university.');
      return;
    }

    final exam = Exam(
      id: widget.examId ?? '',
      universityId: universityId,
      courseId: _courseId!,
      courseCode: _courseCode,
      courseName: _courseName,
      title: _title.text.trim(),
      startsAt: DateTime(
        _date!.year,
        _date!.month,
        _date!.day,
        _time!.hour,
        _time!.minute,
      ),
      durationMinutes: _duration,
      room: _room.text.trim(),
      note: _note.text.trim(),
    );

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(examRepositoryProvider).save(exam);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_isEditing ? 'Changes saved' : 'Exam added')),
      );
      context.pop();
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
    final exams = ref.watch(universityExamsProvider);
    final courses = [
      ...(ref.watch(masterCoursesProvider).value ?? const <MasterCourse>[]),
    ]..sort((a, b) => a.code.toLowerCase().compareTo(b.code.toLowerCase()));

    if (_isEditing && !_prefilled) {
      if (exams.hasError) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit exam')),
          body: const EmptyState(
            icon: Icons.cloud_off_outlined,
            title: "Couldn't load this exam",
            message: 'Check your connection and try again.',
          ),
        );
      }
      final list = exams.value;
      if (list == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit exam')),
          body: const LoadingIndicator(),
        );
      }
      Exam? found;
      for (final e in list) {
        if (e.id == widget.examId) found = e;
      }
      if (found == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit exam')),
          body: const EmptyState(
            icon: Icons.event_busy_outlined,
            title: 'Exam not found',
            message: 'It may have been deleted.',
          ),
        );
      }
      _prefill(found);
      _prefilled = true;
    }

    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit exam' : 'Add exam')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (_error != null) ...[
              Text(
                _error!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
              const SizedBox(height: AppSpacing.md - 4),
            ],
            _PickerTile(
              label: 'Course',
              value: _courseId == null
                  ? 'Choose a course'
                  : '${_courseCode.toUpperCase()} · $_courseName',
              icon: Icons.menu_book_outlined,
              chosen: _courseId != null,
              error: _submitted && _courseId == null
                  ? 'Choose a course.'
                  : null,
              onTap: () => _pickCourse(courses),
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'Exam',
              controller: _title,
              hint: 'e.g. Midterm',
              maxLength: 80,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              validator: (v) => (v ?? '').trim().isEmpty
                  ? 'Enter a name for this exam.'
                  : null,
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final k in _kinds)
                  ChoiceChip(
                    label: Text(k),
                    selected: _title.text.trim() == k,
                    onSelected: (_) => setState(() => _title.text = k),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _PickerTile(
              label: 'Date',
              value: _date == null ? 'Choose a date' : formatFullDate(_date!),
              icon: Icons.calendar_today_outlined,
              chosen: _date != null,
              error: _submitted && _date == null ? 'Choose a date.' : null,
              onTap: _pickDate,
            ),
            const SizedBox(height: AppSpacing.md - 4),
            _PickerTile(
              label: 'Start time',
              value: _time == null ? 'Choose a time' : _time!.format(context),
              icon: Icons.schedule,
              chosen: _time != null,
              error: _submitted && _time == null
                  ? 'Choose a start time.'
                  : null,
              onTap: _pickTime,
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Duration', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in _durations)
                  ChoiceChip(
                    label: Text(_durationLabel(m)),
                    selected: _duration == m,
                    onSelected: (_) => setState(() => _duration = m),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'Room (optional)',
              controller: _room,
              hint: 'e.g. Hall 2',
              maxLength: 60,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AppSpacing.md - 4),
            AppTextField(
              label: 'Note (optional)',
              controller: _note,
              hint: 'e.g. Bring your student card',
              maxLines: 3,
              maxLength: 300,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: _isEditing ? 'Save changes' : 'Add exam',
              icon: Icons.check,
              isLoading: _loading,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.chosen,
    required this.onTap,
    this.error,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool chosen;
  final String? error;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelLarge),
        const SizedBox(height: AppSpacing.sm - 2),
        AppCard(
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Icon(icon, color: scheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: chosen ? null : scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              error!,
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ),
      ],
    );
  }
}
