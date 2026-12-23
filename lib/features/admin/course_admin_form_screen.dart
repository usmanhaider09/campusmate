import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/user_role.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/master_course.dart';
import '../../data/models/user_profile.dart';
import '../../data/repositories/master_course_repository.dart';
import '../auth/auth_controller.dart';
import '../student/courses/course_providers.dart';
import '../student/courses/semester_sheet.dart';
import '../shared/department_field.dart';
import '../shared/live_university_provider.dart';
import 'admin_providers.dart';

/// Create a university course (no [courseId]) or edit an existing one.
class CourseAdminFormScreen extends ConsumerWidget {
  const CourseAdminFormScreen({super.key, this.courseId});

  final String? courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (courseId == null) return const _Form();

    return ref
        .watch(masterCoursesProvider)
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
                  message: 'It may have been removed.',
                  actionLabel: 'Go back',
                  onAction: () => context.pop(),
                ),
              );
            }
            return _Form(initial: matches.first);
          },
        );
  }
}

class _TeacherPick {
  const _TeacherPick(this.id, this.name) : invite = false;

  /// "Invite a teacher" was tapped instead of choosing someone.
  const _TeacherPick.invite() : id = null, name = '', invite = true;

  final String? id;
  final String name;
  final bool invite;
}

class _Form extends ConsumerStatefulWidget {
  const _Form({this.initial});

  final MasterCourse? initial;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  final _formKey = GlobalKey<FormState>();
  final _scroll = ScrollController();
  late final TextEditingController _name;
  late final TextEditingController _code;
  late final TextEditingController _department;
  late final TextEditingController _room;

  late int _credits;
  late String _semester;
  late bool _isActive;
  String? _teacherId;
  String _teacherName = '';
  late Set<int> _days;
  TimeOfDay? _start;
  TimeOfDay? _end;

  bool _loading = false;
  String? _error;
  String? _scheduleError;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final c = widget.initial;
    _name = TextEditingController(text: c?.name ?? '');
    _code = TextEditingController(text: c?.code ?? '');
    _department = TextEditingController(text: c?.department ?? '');
    _room = TextEditingController(text: c?.room ?? '');
    _credits = c?.creditHours ?? 3;
    _semester = c?.semester ?? ref.read(selectedSemesterProvider);
    _isActive = c?.isActive ?? true;
    _teacherId = c?.teacherId;
    _teacherName = c?.teacherName ?? '';
    _days = {...?c?.days};
    _start = _parseTime(c?.startTime);
    _end = _parseTime(c?.endTime);
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _department.dispose();
    _room.dispose();
    _scroll.dispose();
    super.dispose();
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

  static int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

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

  void _clearSchedule() {
    setState(() {
      _days.clear();
      _start = null;
      _end = null;
      _scheduleError = null;
    });
  }

  Future<void> _pickSemester() async {
    final counts = <String, int>{};
    for (final c in ref.read(masterCoursesProvider).value ?? <MasterCourse>[]) {
      counts[c.semester] = (counts[c.semester] ?? 0) + 1;
    }
    final picked = await showSemesterSheet(
      context,
      selected: _semester,
      counts: counts,
    );
    if (picked != null && mounted) setState(() => _semester = picked);
  }

  Future<void> _pickTeacher() async {
    final teachers =
        (ref.read(universityUsersProvider).value ?? <UserProfile>[])
            .where((u) => u.role == UserRole.teacher && u.isActive)
            .toList();
    final loadFailed = ref.read(universityUsersProvider).hasError;
    final picked = await showModalBottomSheet<_TeacherPick>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        final theme = Theme.of(context);
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.7,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.md,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.sm,
                  ),
                  child: Text(
                    'Assign a teacher',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.person_off_outlined),
                  title: const Text('No teacher yet'),
                  selected: _teacherId == null,
                  trailing: _teacherId == null ? const Icon(Icons.check) : null,
                  onTap: () =>
                      Navigator.of(context).pop(const _TeacherPick(null, '')),
                ),
                if (teachers.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          loadFailed
                              ? "Couldn't load teachers. Publish the latest firestore.rules and try again."
                              : 'No teachers in your university yet. Invite a teacher by email. After they sign up and verify their email, they will appear here.',
                          style: theme.textTheme.bodySmall,
                        ),
                        if (!loadFailed) ...[
                          const SizedBox(height: AppSpacing.md),
                          AppButton(
                            label: 'Invite a teacher',
                            icon: Icons.person_add_alt_1_outlined,
                            variant: AppButtonVariant.secondary,
                            onPressed: () =>
                                Navigator.of(context)
                                    .pop(const _TeacherPick.invite()),
                          ),
                        ],
                      ],
                    ),
                  ),
                for (final t in teachers)
                  ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text(t.name.isEmpty ? t.email : t.name),
                    subtitle: Text(t.email),
                    selected: _teacherId == t.uid,
                    trailing: _teacherId == t.uid
                        ? const Icon(Icons.check)
                        : null,
                    onTap: () => Navigator.of(context).pop(
                      _TeacherPick(t.uid, t.name.isEmpty ? t.email : t.name),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    if (picked.invite) {
      // The form stays open underneath, so nothing typed here is lost.
      context.push('/admin/invites');
      return;
    }
    setState(() {
      _teacherId = picked.id;
      _teacherName = picked.name;
    });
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
        // Moving the start time keeps the class length (75 min by default).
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
    if (_minutes(_end!) <= _minutes(_start!)) {
      return 'The end time must be after the start time.';
    }
    return null;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final valid = _formKey.currentState!.validate();
    final scheduleError = _validateSchedule();
    setState(() => _scheduleError = scheduleError);
    if (!valid || scheduleError != null) {
      _toast(scheduleError ?? 'Please fix the highlighted fields.');
      if (!valid) _scrollToTop();
      return;
    }

    final universityId = ref.read(authControllerProvider).user?.universityId;
    if (universityId == null) {
      setState(() => _error = 'Your account is not linked to a university.');
      _scrollToTop();
      return;
    }

    final draft = MasterCourse(
      id: widget.initial?.id ?? '',
      universityId: universityId,
      name: _name.text.trim(),
      code: _code.text.trim(),
      creditHours: _credits,
      semester: _semester,
      department:
          ref
              .read(liveUniversityProvider)
              .value
              ?.resolveDepartment(_department.text) ??
          _department.text.trim(),
      teacherId: _teacherId,
      teacherName: _teacherId == null ? '' : _teacherName,
      days: (_days.toList()..sort()),
      startTime: _fmt(_start),
      endTime: _fmt(_end),
      room: _room.text.trim(),
      isActive: _isActive,
    );

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(masterCourseRepositoryProvider).save(draft);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isEditing ? 'Changes saved' : 'Course created'),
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

    // Keep these streams running while the form is open, so the teacher and
    // semester pickers already have their data when they are tapped.
    ref.watch(universityUsersProvider);
    ref.watch(masterCoursesProvider);
    final university = ref.watch(liveUniversityProvider).value;

    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit course' : 'New course')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md - 4,
          ),
          child: AppButton(
            label: _isEditing ? 'Save changes' : 'Create course',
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
                  _section(
                    context,
                    title: 'Course details',
                    children: [
                      AppTextField(
                        label: 'Course name',
                        hint: 'e.g. Data Structures',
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
                        label: 'Course code',
                        hint: 'e.g. CS201',
                        controller: _code,
                        prefixIcon: Icons.tag,
                        textCapitalization: TextCapitalization.characters,
                        textInputAction: TextInputAction.next,
                        maxLength: 20,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter the course code.'
                            : null,
                      ),
                      DepartmentField(
                        key: ValueKey(university?.id ?? 'none'),
                        departments: university?.departments ?? const [],
                        controller: _department,
                        required: false,
                      ),
                      _labeled(
                        context,
                        'Credit hours',
                        ChoiceChipRow<int>(
                          selected: _credits,
                          onSelected: (n) => setState(() => _credits = n),
                          options: [
                            for (final n in const [1, 2, 3, 4, 5, 6])
                              ChoiceOption(n, '$n'),
                          ],
                        ),
                      ),
                      _labeled(
                        context,
                        'Semester',
                        InkWell(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          onTap: _pickSemester,
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.calendar_month_outlined),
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
                        'Teacher',
                        InkWell(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          onTap: _pickTeacher,
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.person_outline),
                              suffixIcon: Icon(Icons.expand_more),
                            ),
                            child: Text(
                              _teacherId == null
                                  ? 'No teacher yet'
                                  : _teacherName,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Course is active'),
                        subtitle: const Text(
                          'Inactive courses are hidden from students.',
                        ),
                        value: _isActive,
                        onChanged: (v) => setState(() => _isActive = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _section(
                    context,
                    title: 'Class schedule (optional)',
                    trailing:
                        (_days.isNotEmpty || _start != null || _end != null)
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
                              FilterChip(
                                label: Text(MasterCourse.dayShort[i]),
                                selected: _days.contains(i + 1),
                                onSelected: (_) => setState(() {
                                  _scheduleError = null;
                                  if (!_days.add(i + 1)) _days.remove(i + 1);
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
