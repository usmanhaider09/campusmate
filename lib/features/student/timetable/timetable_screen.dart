
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/next_class.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/utils/timetable_utils.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/course.dart';
import '../assignments/course_picker_sheet.dart';
import '../courses/course_providers.dart';
import '../courses/schedule_providers.dart';
import '../courses/semester_sheet.dart';
import 'timetable_widgets.dart';
import 'week_grid.dart';

enum _View { day, week }

class TimetableScreen extends ConsumerStatefulWidget {
  const TimetableScreen({super.key});

  @override
  ConsumerState<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends ConsumerState<TimetableScreen> {
  Timer? _timer;
  DateTime _now = DateTime.now();
  DateTime _selected = dateOnly(DateTime.now());
  _View _view = _View.day;

  @override
  void initState() {
    super.initState();
    // Keeps "Now", "Up next" and the week's "now" line fresh.
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  bool get _isTodaySelected => _selected == dateOnly(_now);
  bool get _isThisWeek => mondayOf(_selected) == mondayOf(_now);

  void _goToday() => setState(() => _selected = dateOnly(_now));
  void _shift(int days) => setState(() => _selected = addDays(_selected, days));

  Future<void> _editTimes(List<Course> courses) async {
    final own = courses.where((c) => !isOfficialScheduleCourse(c)).toList();
    final pick = await showCoursePickerSheet(
      context,
      courses: own,
      selectedId: null,
      title: 'Edit class times for…',
    );
    final id = pick?.id;
    if (id != null && mounted) context.push('/student/courses/$id/edit');
  }

  @override
  Widget build(BuildContext context) {
    final coursesAsync = ref.watch(scheduleCoursesProvider);
    final semester = ref.watch(selectedSemesterProvider);
    final all = coursesAsync.value ?? const <Course>[];
    final inSemester = all.where((c) => c.semester == semester).toList();

    Widget body;
    if (coursesAsync.hasError) {
      body = EmptyState(
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load your timetable",
        message: 'Check your connection, and that the latest firestore.rules are published.',
        actionLabel: 'Try again',
        onAction: () => ref.invalidate(scheduleCoursesProvider),
      );
    } else if (coursesAsync.value == null) {
      body = const LoadingIndicator(message: 'Loading your timetable…');
    } else {
      body = _content(all, inSemester, semester);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Timetable'),
        actions: [
          IconButton(
            tooltip: 'Edit class times',
            icon: const Icon(Icons.edit_calendar_outlined),
            onPressed: inSemester.any((c) => !isOfficialScheduleCourse(c))
                ? () => _editTimes(inSemester)
                : null,
          ),
        ],
      ),
      body: body,
    );
  }

  Widget _content(List<Course> all, List<Course> inSemester, String semester) {
    final scheduled = inSemester.where((c) => c.hasSchedule).toList();
    final unscheduled = inSemester.where((c) => !c.hasSchedule).toList();

    final counts = <String, int>{};
    for (final c in all) {
      counts[c.semester] = (counts[c.semester] ?? 0) + 1;
    }

    final header = _SemesterButton(
      label: semester,
      summary: inSemester.isEmpty
          ? 'No courses yet'
          : '${scheduled.length} of ${inSemester.length} ${inSemester.length == 1 ? 'course' : 'courses'} scheduled',
      onTap: () async {
        final picked = await showSemesterSheet(
          context,
          selected: semester,
          counts: counts,
        );
        if (picked != null) {
          ref.read(selectedSemesterProvider.notifier).select(picked);
        }
      },
    );

    if (inSemester.isEmpty) {
      return Column(
        children: [
          Padding(padding: const EdgeInsets.all(AppSpacing.md), child: header),
          Expanded(
            child: EmptyState(
              icon: Icons.calendar_month_outlined,
              title: 'No courses in $semester',
              message: 'Your timetable is built from your courses. Add a course with its class days and times.',
              actionLabel: 'Add a course',
              onAction: () => context.push('/student/courses/new'),
            ),
          ),
        ],
      );
    }

    if (scheduled.isEmpty) {
      return Column(
        children: [
          Padding(padding: const EdgeInsets.all(AppSpacing.md), child: header),
          Expanded(
            child: EmptyState(
              icon: Icons.event_busy_outlined,
              title: 'No timetable yet',
              message: 'Add class days and times to your courses and your weekly timetable builds itself.',
              actionLabel: 'Add class times',
              onAction: () => _editTimes(inSemester),
            ),
          ),
        ],
      );
    }

    final theme = Theme.of(context);
    final conflicts = findAllConflicts(scheduled);
    final weekStart = mondayOf(_selected);
    final weekEnd = addDays(weekStart, 6);
    final today = dateOnly(_now);
    final showToday = _view == _View.day ? !_isTodaySelected : !_isThisWeek;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: _view == _View.day
          ? (details) {
              final v = details.primaryVelocity ?? 0;
              if (v < -250) _shift(1);
              if (v > 250) _shift(-1);
            }
          : null,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.xl,
        ),
        children: staggered(
          [
            header,
            ChoiceChipRow<_View>(
              selected: _view,
              onSelected: (v) => setState(() => _view = v),
              options: const [
                ChoiceOption(_View.day, 'Day'),
                ChoiceOption(_View.week, 'Week'),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${formatShortDate(weekStart)} – ${formatShortDate(weekEnd)}',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (showToday)
                  TextButton(onPressed: _goToday, child: const Text('Today')),
                IconButton(
                  tooltip: 'Previous week',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _shift(-7),
                ),
                IconButton(
                  tooltip: 'Next week',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => _shift(7),
                ),
              ],
            ),
            if (conflicts.isNotEmpty) ConflictBanner(conflicts: conflicts),
            if (_view == _View.day) ...[
              WeekStrip(
                weekStart: weekStart,
                selected: _selected,
                today: today,
                countFor: (day) => classesOn(scheduled, day).length,
                onSelect: (day) => setState(() => _selected = day),
              ),
              _dayContent(scheduled),
            ] else
              WeekGrid(
                courses: scheduled,
                weekStart: weekStart,
                now: _now,
                onCourseTap: (c) => context.push(scheduleCourseRoute(c)),
                onDayTap: (day) => setState(() {
                  _selected = day;
                  _view = _View.day;
                }),
              ),
            if (unscheduled.isNotEmpty)
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${unscheduled.length} ${unscheduled.length == 1 ? 'course has' : 'courses have'} no class times yet, so ${unscheduled.length == 1 ? 'it is' : 'they are'} not in your timetable.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    TextButton(
                      onPressed: () => _editTimes(unscheduled),
                      child: const Text('Add times'),
                    ),
                  ],
                ),
              ),
          ],
          startMs: 40,
          stepMs: 50,
          gap: AppSpacing.md - 2,
        ),
      ),
    );
  }

  Widget _dayContent(List<Course> scheduled) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final slots = classesOn(scheduled, _selected);
    final flags = overlapFlags(slots);
    final isToday = _isTodaySelected;
    final nextIndex = isToday
        ? slots.indexWhere((s) => s.start.isAfter(_now))
        : -1;
    final dayKey = '${_selected.year}-${_selected.month}-${_selected.day}';

    final children = <Widget>[
      Row(
        children: [
          Expanded(
            child: Text(
              formatLongDate(_selected),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleLarge,
            ),
          ),
          if (isToday) const StatusBadge(label: 'Today', tone: BadgeTone.info),
        ],
      ),
      const SizedBox(height: 2),
      Text(
        slots.isEmpty
            ? 'No classes'
            : '${slots.length} ${slots.length == 1 ? 'class' : 'classes'}',
        style: theme.textTheme.bodySmall,
      ),
      const SizedBox(height: AppSpacing.md - 4),
    ];

    if (slots.isEmpty) {
      final next = nextClass(scheduled, _now);
      children.add(
        Reveal(
          key: ValueKey('free_$dayKey'),
          child: AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg - 2),
            child: Row(
              children: [
                Container(
                  height: 52,
                  width: 52,
                  decoration: BoxDecoration(
                    color: scheme.secondary.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.wb_sunny_outlined, color: scheme.secondary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'A little breathing room',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        next == null
                            ? 'No classes on this day. Use it to study or rest.'
                            : 'No classes on this day. Your next class is ${next.course.code.toUpperCase()} · ${untilLabel(next, _now)}.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      );
    }

    for (var i = 0; i < slots.length; i++) {
      if (i > 0) {
        final gap = slots[i].start.difference(slots[i - 1].end).inMinutes;
        if (gap > 0) {
          children.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: BreakRow(minutes: gap),
            ),
          );
        }
      }
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Reveal(
            key: ValueKey('${dayKey}_${slots[i].course.id}'),
            delay: Duration(milliseconds: (i < 8 ? i : 8) * 60),
            child: ClassTile(
              slot: slots[i],
              now: _now,
              isToday: isToday,
              isNext: i == nextIndex,
              overlapsWith: flags[i] ? overlapNames(slots, i) : '',
              onTap: () =>
                  context.push(scheduleCourseRoute(slots[i].course)),
            ),
          ),
        ),
      );
    }

    if (isToday && slots.every((s) => s.hasEnded(_now))) {
      children.add(
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Icon(Icons.task_alt, color: scheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  "You're done for today. Time to review, or rest.",
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}

class _SemesterButton extends StatelessWidget {
  const _SemesterButton({
    required this.label,
    required this.summary,
    required this.onTap,
  });

  final String label;
  final String summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.calendar_month_outlined, color: scheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.titleSmall),
                Text(summary, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          Icon(Icons.expand_more, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}
