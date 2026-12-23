import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/link_utils.dart';
import '../../core/utils/time_format.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/course_content.dart';
import '../../data/repositories/course_content_repository.dart';
import '../../data/repositories/course_records_repository.dart';
import '../auth/auth_controller.dart';
import '../shared/upload_helper.dart';
import 'teacher_providers.dart';

/// Publish a new assignment (no [assignmentId]) or edit a published one.
class PublishAssignmentScreen extends ConsumerWidget {
  const PublishAssignmentScreen({
    super.key,
    required this.courseId,
    this.assignmentId,
  });

  final String courseId;
  final String? assignmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (assignmentId == null) return _Form(courseId: courseId);

    return ref
        .watch(courseAssignmentsProvider(courseId))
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
            return _Form(courseId: courseId, initial: matches.first);
          },
        );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.courseId, this.initial});

  final String courseId;
  final CourseAssignment? initial;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  final _formKey = GlobalKey<FormState>();
  final _scroll = ScrollController();
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _maxMarks;
  late final TextEditingController _attachment;
  late DateTime _date;
  late TimeOfDay _time;

  bool _loading = false;
  String? _error;
  String? _dueError;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final a = widget.initial;
    _title = TextEditingController(text: a?.title ?? '');
    _description = TextEditingController(text: a?.description ?? '');
    _maxMarks = TextEditingController(
      text: (a == null || a.maxMarks == null) ? '' : formatMarks(a.maxMarks!),
    );
    _attachment = TextEditingController(text: a?.attachmentUrl ?? '');
    // A new assignment starts as "tomorrow, 23:59"; the teacher can change it.
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final due =
        a?.dueAt ??
        DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 23, 59);
    _date = DateTime(due.year, due.month, due.day);
    _time = TimeOfDay(hour: due.hour, minute: due.minute);
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _maxMarks.dispose();
    _attachment.dispose();
    _scroll.dispose();
    super.dispose();
  }

  DateTime get _dueAt =>
      DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);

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

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
      helpText: 'Due date',
    );
    if (picked != null && mounted) {
      setState(() {
        _date = picked;
        _dueError = null;
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: 'Due time',
    );
    if (picked != null && mounted) {
      setState(() {
        _time = picked;
        _dueError = null;
      });
    }
  }

  String? _validateMarks(String? v) {
    final text = (v ?? '').trim();
    if (text.isEmpty) return null;
    final n = double.tryParse(text);
    if (n == null || n <= 0) return 'Enter a number above 0, or leave empty.';
    if (n > 1000) return 'That is too many marks.';
    return null;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final valid = _formKey.currentState!.validate();
    final dueError = (!_isEditing && !_dueAt.isAfter(DateTime.now()))
        ? 'Choose a due date and time in the future.'
        : null;
    setState(() => _dueError = dueError);
    if (!valid || dueError != null) {
      _toast(dueError ?? 'Please fix the highlighted fields.');
      if (!valid) _scrollToTop();
      return;
    }

    final me = ref.read(authControllerProvider).user;
    if (me == null) return;

    final marksText = _maxMarks.text.trim();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(courseContentRepositoryProvider)
          .saveAssignment(
            courseId: widget.courseId,
            id: widget.initial?.id ?? '',
            title: _title.text.trim(),
            description: _description.text.trim(),
            dueAt: _dueAt,
            authorId: me.uid,
            attachmentUrl: normalizeLink(_attachment.text) ?? '',
            maxMarks: marksText.isEmpty ? null : double.parse(marksText),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isEditing ? 'Changes saved' : 'Assignment published'),
        ),
      );
      context.pop();
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
      _toast(e.message);
      _scrollToTop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit assignment' : 'Publish assignment'),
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
            label: _isEditing ? 'Save changes' : 'Publish to course',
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
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.md + 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppTextField(
                          label: 'Title',
                          hint: 'e.g. Assignment 1: Sorting algorithms',
                          controller: _title,
                          prefixIcon: Icons.assignment_outlined,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.next,
                          maxLength: 120,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Enter a title.'
                              : null,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          label: 'Instructions (optional)',
                          hint: 'What should students do?',
                          controller: _description,
                          prefixIcon: Icons.notes,
                          textCapitalization: TextCapitalization.sentences,
                          maxLines: 5,
                          maxLength: 1500,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          label: 'Total marks (optional)',
                          hint: 'e.g. 10',
                          helper: 'Needed so this assignment counts in the course total. Leave empty only if it is not marked.',
                          controller: _maxMarks,
                          prefixIcon: Icons.grade_outlined,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
                          validator: _validateMarks,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text('Due', style: theme.textTheme.labelLarge),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                                onTap: _pickDate,
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    prefixIcon: Icon(Icons.event_outlined),
                                  ),
                                  child: Text(
                                    formatShortDate(_date),
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md - 4),
                            Expanded(
                              flex: 2,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                                onTap: _pickTime,
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    prefixIcon: Icon(Icons.schedule),
                                  ),
                                  child: Text(
                                    formatTime(_dueAt),
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_dueError != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            _dueError!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.md + 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppTextField(
                          label: 'File link (optional)',
                          hint:
                              'Paste a Google Drive, Dropbox or OneDrive link',
                          controller: _attachment,
                          prefixIcon: Icons.link,
                          keyboardType: TextInputType.url,
                          maxLength: 500,
                          validator: (v) =>
                              validateFileLink(v, required: false),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        const UploadHelper(forTeacher: true),
                      ],
                    ),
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
