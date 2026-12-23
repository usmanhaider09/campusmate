import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/hero_colors.dart';
import '../../../core/utils/assignment_status.dart';
import '../../../core/utils/official_task.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/assignment.dart';
import '../../../data/models/course.dart';
import '../courses/course_providers.dart';
import '../courses/schedule_providers.dart';
import 'assignment_actions.dart';
import 'assignment_card.dart';
import 'assignment_providers.dart';
import 'course_picker_sheet.dart';
import 'official_task_card.dart';
import 'official_tasks_provider.dart';

enum _Filter { all, pending, overdue, done }

enum _Sort { due, priority }

/// One row of the Tasks list: the student's own assignment, or a teacher's
/// official assignment.
class _Entry {
  const _Entry({this.personal, this.official});

  final Assignment? personal;
  final OfficialTask? official;

  String get key => personal != null ? personal!.id : 'o-${official!.id}';

  DateTime get dueAt =>
      personal != null ? personal!.dueAt : official!.assignment.dueAt;

  bool get isDone =>
      personal != null ? personal!.isCompleted : official!.isDone;

  AssignmentStatus statusAt(DateTime now) =>
      personal != null ? statusOf(personal!, now) : official!.statusAt(now);

  /// Matches the id of the course in the course filter.
  String get courseKey => personal != null
      ? personal!.courseId
      : '$officialCoursePrefix${official!.courseId}';

  int get priorityRank => personal?.priority.rank ?? 0;
}

class AssignmentsScreen extends ConsumerStatefulWidget {
  const AssignmentsScreen({super.key});

  @override
  ConsumerState<AssignmentsScreen> createState() => _AssignmentsScreenState();
}

class _AssignmentsScreenState extends ConsumerState<AssignmentsScreen> {
  final _search = TextEditingController();
  String _query = '';
  _Filter _filter = _Filter.all;
  _Sort _sort = _Sort.due;
  String? _courseId;

  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    // Keeps "due in ..." and overdue labels fresh while the screen is open.
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _add() => context.push('/student/assignments/new');

  Future<void> _pickCourse(List<Course> courses) async {
    final pick = await showCoursePickerSheet(
      context,
      courses: courses,
      selectedId: _courseId,
      includeAll: true,
      title: 'Filter by course',
    );
    if (pick != null && mounted) setState(() => _courseId = pick.id);
  }

  @override
  Widget build(BuildContext context) {
    final assignmentsAsync = ref.watch(assignmentsProvider);
    final coursesAsync = ref.watch(coursesProvider);
    final official = ref.watch(officialTasksProvider);
    // Own courses plus the joined university courses, for the course filter.
    final pickerCourses = ref.watch(scheduleCoursesProvider).value;

    Widget body;
    if (assignmentsAsync.hasError || coursesAsync.hasError) {
      body = EmptyState(
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load your assignments",
        message: 'Check your connection, and that the latest firestore.rules are published.',
        actionLabel: 'Try again',
        onAction: () {
          ref.invalidate(assignmentsProvider);
          ref.invalidate(coursesProvider);
        },
      );
    } else {
      final assignments = assignmentsAsync.value;
      final courses = coursesAsync.value;
      body = (assignments == null || courses == null)
          ? const LoadingIndicator(message: 'Loading your assignments…')
          : _content(assignments, courses, official, pickerCourses ?? courses);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Assignments')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Add assignment'),
      ),
      body: body,
    );
  }

  Widget _content(
    List<Assignment> personal,
    List<Course> courses,
    List<OfficialTask> official,
    List<Course> pickerCourses,
  ) {
    final courseById = {for (final c in courses) c.id: c};
    final pickerById = {for (final c in pickerCourses) c.id: c};
    final now = _now;

    final all = <_Entry>[
      for (final a in personal) _Entry(personal: a),
      for (final t in official) _Entry(official: t),
    ];

    final base = _courseId == null
        ? all
        : all.where((e) => e.courseKey == _courseId).toList();

    int count(AssignmentStatus s) =>
        base.where((e) => e.statusAt(now) == s).length;
    final pending = count(AssignmentStatus.pending);
    final overdue = count(AssignmentStatus.overdue);
    final done = count(AssignmentStatus.completed);

    final q = _query.trim().toLowerCase();
    final shown = base.where((e) {
      final status = e.statusAt(now);
      final passesFilter = switch (_filter) {
        _Filter.all => true,
        _Filter.pending => status == AssignmentStatus.pending,
        _Filter.overdue => status == AssignmentStatus.overdue,
        _Filter.done => status == AssignmentStatus.completed,
      };
      if (!passesFilter) return false;
      if (q.isEmpty) return true;

      if (e.personal != null) {
        final a = e.personal!;
        final course = courseById[a.courseId];
        return a.title.toLowerCase().contains(q) ||
            (course?.code.toLowerCase().contains(q) ?? false) ||
            (course?.name.toLowerCase().contains(q) ?? false);
      }
      final t = e.official!;
      return t.assignment.title.toLowerCase().contains(q) ||
          t.courseCode.toLowerCase().contains(q) ||
          t.courseName.toLowerCase().contains(q);
    }).toList();

    shown.sort((x, y) {
      final xDone = x.isDone ? 1 : 0;
      final yDone = y.isDone ? 1 : 0;
      if (xDone != yDone) return xDone.compareTo(yDone);
      if (x.isDone) return y.dueAt.compareTo(x.dueAt);
      if (_sort == _Sort.priority) {
        final byPriority = y.priorityRank.compareTo(x.priorityRank);
        if (byPriority != 0) return byPriority;
      }
      return x.dueAt.compareTo(y.dueAt);
    });

    Widget list;
    if (all.isEmpty) {
      list = EmptyState(
        icon: Icons.assignment_outlined,
        title: pickerCourses.isEmpty
            ? 'Add a course first'
            : 'No assignments yet',
        message: pickerCourses.isEmpty
            ? 'Assignments belong to a course. Add your first course, then come back to track your deadlines.'
            : 'Your teachers\' assignments will appear here. You can also add your own and never lose track of a deadline.',
        actionLabel: pickerCourses.isEmpty ? 'Add a course' : 'Add assignment',
        onAction: pickerCourses.isEmpty
            ? () => context.push('/student/courses/new')
            : _add,
      );
    } else if (shown.isEmpty) {
      list = _emptyFor(base.isEmpty);
    } else {
      list = ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          110,
        ),
        itemCount: shown.length,
        separatorBuilder: (context, index) =>
            const SizedBox(height: AppSpacing.md - 4),
        itemBuilder: (context, index) {
          final e = shown[index];
          final Widget card = e.personal != null
              ? AssignmentCard(
                  assignment: e.personal!,
                  course: courseById[e.personal!.courseId],
                  now: now,
                  onTap: () =>
                      context.push('/student/assignments/${e.personal!.id}'),
                  onToggle: () => setAssignmentDone(
                    context,
                    e.personal!,
                    !e.personal!.isCompleted,
                  ),
                )
              : OfficialTaskCard(
                  task: e.official!,
                  now: now,
                  onTap: () => context.push(e.official!.route),
                );
          return Reveal(
            key: ValueKey(e.key),
            delay: Duration(milliseconds: (index < 8 ? index : 8) * 50),
            child: card,
          );
        },
      );
    }

    final course = _courseId == null ? null : pickerById[_courseId];

    return Column(
      children: [
        if (all.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.md - 4,
            ),
            child: Reveal(
              child: _SummaryCard(
                pending: pending,
                overdue: overdue,
                done: done,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Reveal(
              delay: const Duration(milliseconds: 80),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        boxShadow: AppShadows.soft(context),
                      ),
                      child: TextField(
                        controller: _search,
                        onChanged: (v) => setState(() => _query = v),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Search assignments',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    _search.clear();
                                    setState(() => _query = '');
                                  },
                                ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _FilterButton(
                    active: _courseId != null,
                    onTap: () => _pickCourse(pickerCourses),
                  ),
                ],
              ),
            ),
          ),
          if (course != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                0,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: InputChip(
                  label: Text(course.code.toUpperCase()),
                  avatar: CircleAvatar(
                    radius: 6,
                    backgroundColor: course.color,
                  ),
                  onDeleted: () => setState(() => _courseId = null),
                  deleteButtonTooltipMessage: 'Show all courses',
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md - 4,
              AppSpacing.md,
              0,
            ),
            child: Reveal(
              delay: const Duration(milliseconds: 140),
              child: ChoiceChipRow<_Filter>(
                selected: _filter,
                onSelected: (v) => setState(() => _filter = v),
                options: [
                  ChoiceOption(_Filter.all, 'All · ${base.length}'),
                  ChoiceOption(_Filter.pending, 'Pending · $pending'),
                  ChoiceOption(_Filter.overdue, 'Overdue · $overdue'),
                  ChoiceOption(_Filter.done, 'Done · $done'),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md - 4,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Reveal(
              delay: const Duration(milliseconds: 200),
              child: Row(
                children: [
                  Text(
                    'Sort by',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(width: AppSpacing.md - 4),
                  Expanded(
                    child: ChoiceChipRow<_Sort>(
                      selected: _sort,
                      onSelected: (v) => setState(() => _sort = v),
                      options: const [
                        ChoiceOption(_Sort.due, 'Due date'),
                        ChoiceOption(_Sort.priority, 'Priority'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        Expanded(child: list),
      ],
    );
  }

  Widget _emptyFor(bool courseHasNone) {
    if (courseHasNone) {
      return EmptyState(
        icon: Icons.assignment_outlined,
        title: 'No assignments for this course',
        message: 'Nothing has been added for it yet.',
        actionLabel: 'Show all courses',
        onAction: () => setState(() => _courseId = null),
      );
    }
    if (_query.trim().isNotEmpty) {
      return EmptyState(
        icon: Icons.search_off,
        title: 'No matching assignments',
        message:
            'We couldn\'t find "${_query.trim()}". Try another title or course code.',
        actionLabel: 'Clear search',
        onAction: () {
          _search.clear();
          setState(() => _query = '');
        },
      );
    }
    return switch (_filter) {
      _Filter.pending => const EmptyState(
        icon: Icons.celebration_outlined,
        title: "You're all caught up",
        message: 'No pending assignments right now. Nice work.',
      ),
      _Filter.overdue => const EmptyState(
        icon: Icons.verified_outlined,
        title: 'Nothing overdue',
        message: 'Every deadline is under control.',
      ),
      _Filter.done => const EmptyState(
        icon: Icons.task_alt_outlined,
        title: 'No completed assignments yet',
        message: 'Tap the circle on your own assignment when you finish it. A teacher\'s assignment is done once you hand it in.',
      ),
      _Filter.all => const EmptyState(
        icon: Icons.assignment_outlined,
        title: 'No assignments',
        message: 'Nothing to show.',
      ),
    };
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Filter by course',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 52,
          width: 52,
          decoration: BoxDecoration(
            color: active ? scheme.primary : scheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: active ? scheme.primary : scheme.outline),
            boxShadow: active
                ? AppShadows.glow(scheme.primary, alpha: 0.30)
                : AppShadows.soft(context),
          ),
          child: Icon(
            Icons.tune,
            color: active ? scheme.onPrimary : scheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.pending,
    required this.overdue,
    required this.done,
  });

  final int pending;
  final int overdue;
  final int done;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hero = HeroColors.of(context);
    final total = pending + overdue + done;
    final progress = total == 0 ? 0.0 : done / total;
    final open = pending + overdue;

    return AppCard(
      color: hero.background,
      padding: const EdgeInsets.all(AppSpacing.md + 4),
      child: Stack(
        children: [
          Positioned(
            right: -30,
            top: -40,
            child: Container(
              height: 120,
              width: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hero.circle,
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'YOUR WORKLOAD',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: hero.muted,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  open == 0
                      ? 'All caught up'
                      : '$open to do${overdue > 0 ? ' · $overdue overdue' : ''}',
                  style: theme.textTheme.titleLarge?.copyWith(color: hero.ink),
                ),
                const SizedBox(height: AppSpacing.md - 2),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => LinearProgressIndicator(
                      value: value,
                      minHeight: 8,
                      color: hero.accent,
                      backgroundColor: hero.track,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$done of $total done',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: hero.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
