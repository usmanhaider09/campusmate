import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/enrollment.dart';
import '../../data/repositories/course_records_repository.dart';
import '../auth/auth_controller.dart';
import 'teacher_providers.dart';

/// The teacher marks official attendance for one course, one day at a time.
class MarkAttendanceScreen extends ConsumerStatefulWidget {
  const MarkAttendanceScreen({super.key, required this.courseId});

  final String courseId;

  @override
  ConsumerState<MarkAttendanceScreen> createState() =>
      _MarkAttendanceScreenState();
}

class _MarkAttendanceScreenState extends ConsumerState<MarkAttendanceScreen> {
  late DateTime _day = _only(DateTime.now());
  Map<String, OfficialAttendance> _marks = {};
  bool _loading = true;
  bool _saving = false;
  bool _failed = false;

  static DateTime _only(DateTime d) => DateTime(d.year, d.month, d.day);

  bool get _isToday => _day == _only(DateTime.now());

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _load() async {
    final day = _day;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final saved = await ref
          .read(courseRecordsRepositoryProvider)
          .loadAttendance(widget.courseId, day);
      if (!mounted || day != _day) return;
      setState(() {
        _marks = saved;
        _loading = false;
      });
    } on AppException catch (e) {
      if (!mounted || day != _day) return;
      setState(() {
        _marks = {};
        _loading = false;
        _failed = true;
      });
      _snack(e.message);
    }
  }

  void _changeDay(DateTime d) {
    final target = _only(d);
    if (target.isAfter(_only(DateTime.now()))) return;
    setState(() => _day = target);
    _load();
  }

  void _shift(int days) =>
      _changeDay(DateTime(_day.year, _day.month, _day.day + days));

  Future<void> _pick() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(now.year - 1, now.month, now.day),
      lastDate: _only(now),
    );
    if (picked != null) _changeDay(picked);
  }

  void _markAllPresent(List<Enrollment> students) {
    setState(() {
      _marks = {
        for (final s in students) s.studentUid: OfficialAttendance.present,
      };
    });
  }

  Future<void> _save(List<Enrollment> students) async {
    final user = ref.read(authControllerProvider).user;
    if (user == null) return;

    final current = {for (final s in students) s.studentUid};
    final toSave = {
      for (final e in _marks.entries)
        if (current.contains(e.key)) e.key: e.value,
    };
    if (toSave.isEmpty) {
      _snack('Mark at least one student first.');
      return;
    }

    setState(() => _saving = true);
    try {
      await ref
          .read(courseRecordsRepositoryProvider)
          .saveAttendance(
            courseId: widget.courseId,
            day: _day,
            marks: toSave,
            markedBy: user.uid,
          );
      _snack('Attendance saved');
    } on AppException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final studentsAsync = ref.watch(enrollmentsProvider(widget.courseId));
    final students = studentsAsync.value ?? const <Enrollment>[];

    int count(OfficialAttendance s) =>
        students.where((e) => _marks[e.studentUid] == s).length;
    final unmarked = students.where((e) => _marks[e.studentUid] == null).length;

    Widget body;
    if (studentsAsync.hasError) {
      body = const EmptyState(
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load students",
        message: 'Check your connection, and that the latest firestore.rules are published.',
      );
    } else if (studentsAsync.value == null) {
      body = const LoadingIndicator();
    } else if (students.isEmpty) {
      body = const EmptyState(
        icon: Icons.groups_outlined,
        title: 'No students yet',
        message: 'Share the join code from the Students page. Once students join, you can mark their attendance here.',
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        children: [
          _dateBar(theme),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StatusBadge(
                label: '${count(OfficialAttendance.present)} present',
                tone: BadgeTone.success,
              ),
              StatusBadge(
                label: '${count(OfficialAttendance.absent)} absent',
                tone: BadgeTone.danger,
              ),
              StatusBadge(
                label: '${count(OfficialAttendance.late)} late',
                tone: BadgeTone.warning,
              ),
              StatusBadge(label: '$unmarked not marked'),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: LoadingIndicator(message: 'Loading this day…'),
            )
          else ...[
            if (_failed)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: AppButton(
                  label: 'Try again',
                  icon: Icons.refresh,
                  variant: AppButtonVariant.secondary,
                  onPressed: _load,
                ),
              ),
            for (final s in students) ...[
              _studentTile(theme, s),
              const SizedBox(height: AppSpacing.md - 4),
            ],
          ],
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Attendance')),
      body: body,
      bottomNavigationBar: students.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.md - 4,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'All present',
                        icon: Icons.done_all,
                        variant: AppButtonVariant.secondary,
                        onPressed: _loading
                            ? null
                            : () => _markAllPresent(students),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md - 4),
                    Expanded(
                      flex: 2,
                      child: AppButton(
                        label: 'Save attendance',
                        icon: Icons.check,
                        isLoading: _saving,
                        onPressed: _loading ? null : () => _save(students),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _dateBar(ThemeData theme) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous day',
            icon: const Icon(Icons.chevron_left),
            onPressed: _loading ? null : () => _shift(-1),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: _loading ? null : _pick,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    Text(
                      formatLongDate(_day),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      _isToday ? '${_day.year} · Today' : '${_day.year}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next day',
            icon: const Icon(Icons.chevron_right),
            onPressed: (_loading || _isToday) ? null : () => _shift(1),
          ),
        ],
      ),
    );
  }

  Widget _studentTile(ThemeData theme, Enrollment s) {
    final mark = _marks[s.studentUid];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.studentName.isEmpty ? 'Student' : s.studentName,
            style: theme.textTheme.titleSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (s.studentNumber.isNotEmpty)
            Text(s.studentNumber, style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.sm + 2),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<OfficialAttendance>(
              emptySelectionAllowed: true,
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: OfficialAttendance.present,
                  label: Text('Present'),
                ),
                ButtonSegment(
                  value: OfficialAttendance.absent,
                  label: Text('Absent'),
                ),
                ButtonSegment(
                  value: OfficialAttendance.late,
                  label: Text('Late'),
                ),
              ],
              selected: mark == null
                  ? <OfficialAttendance>{}
                  : <OfficialAttendance>{mark},
              onSelectionChanged: (selection) {
                setState(() {
                  if (selection.isEmpty) {
                    _marks.remove(s.studentUid);
                  } else {
                    _marks[s.studentUid] = selection.first;
                  }
                });
              },
            ),
          ),
        ],
      ),
    );
  }
}
