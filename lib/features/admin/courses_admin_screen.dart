import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/master_course.dart';
import '../../data/models/university.dart';
import '../../data/repositories/master_course_repository.dart';
import '../shared/live_university_provider.dart';
import 'admin_providers.dart';
import 'teacher_picker_sheet.dart';

const _noDepartment = 'No department';

/// The university's own course list. By default every course is shown. The
/// chips filter by department, and each course can get a teacher right here.
class CoursesAdminScreen extends ConsumerStatefulWidget {
  const CoursesAdminScreen({super.key});

  @override
  ConsumerState<CoursesAdminScreen> createState() => _CoursesAdminScreenState();
}

class _CoursesAdminScreenState extends ConsumerState<CoursesAdminScreen> {
  final _search = TextEditingController();
  String? _semester; // null = every semester
  String? _department; // null = every department

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _deptOf(MasterCourse c, University? uni) {
    final raw = c.department.trim();
    if (raw.isEmpty) return _noDepartment;
    return uni?.resolveDepartment(raw) ?? raw;
  }

  Future<void> _assignTeacher(MasterCourse course) async {
    final choice = await showTeacherPickerSheet(
      context,
      ref,
      currentId: course.teacherId,
    );
    if (choice == null || !mounted) return;
    if (choice.invite) {
      context.push('/admin/invites');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(masterCourseRepositoryProvider)
          .assignTeacher(
            course.id,
            teacherId: choice.id,
            teacherName: choice.name,
          );
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              choice.id == null
                  ? 'Teacher removed from ${course.code.toUpperCase()}'
                  : '${choice.name} assigned to ${course.code.toUpperCase()}',
            ),
          ),
        );
    } on AppException catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final courses = ref.watch(masterCoursesProvider);
    final university = ref.watch(liveUniversityProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('University courses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/admin/courses/new'),
        icon: const Icon(Icons.add),
        label: const Text('New course'),
      ),
      body: courses.when(
        loading: () => const LoadingIndicator(),
        error: (error, stack) => const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load courses",
          message: 'Check your connection, and that the latest firestore.rules are published.',
        ),
        data: (all) => _body(context, all, university),
      ),
    );
  }

  Widget _body(BuildContext context, List<MasterCourse> all, University? uni) {
    final theme = Theme.of(context);

    final semesters = {for (final c in all) c.semester}.toList()
      ..sort((a, b) => b.compareTo(a));
    final semester = semesters.contains(_semester) ? _semester : null;
    final withoutTeacher = all.where((c) => c.teacherId == null).length;

    // Departments that have courses: the official list first, then others.
    final counts = <String, int>{};
    for (final c in all) {
      final d = _deptOf(c, uni);
      counts[d] = (counts[d] ?? 0) + 1;
    }
    final official = [
      for (final d in uni?.departments ?? const <Department>[]) d.name,
    ];
    final keys = <String>[
      for (final name in official)
        if (counts.containsKey(name)) name,
      ...(counts.keys
          .where((k) => !official.contains(k) && k != _noDepartment)
          .toList()
        ..sort()),
      if (counts.containsKey(_noDepartment)) _noDepartment,
    ];
    final department = keys.contains(_department) ? _department : null;

    // Every filter except the department, so each chip can show its count.
    final query = _search.text.trim().toLowerCase();
    bool matches(MasterCourse c) {
      if (semester != null && c.semester != semester) return false;
      if (query.isEmpty) return true;
      return c.name.toLowerCase().contains(query) ||
          c.code.toLowerCase().contains(query) ||
          c.teacherName.toLowerCase().contains(query);
    }

    final scoped = all
        .where((c) => department == null || _deptOf(c, uni) == department)
        .toList();
    final shown = scoped.where(matches).toList();
    final scopedNeedTeacher = scoped.where((c) => c.teacherId == null).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md + 4,
        AppSpacing.md,
        AppSpacing.md + 4,
        96,
      ),
      children: [
        Reveal(
          child: HeroCard(
            tint: AppTints.lavender,
            builder: (context, style) => Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${all.length}',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: style.strong,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        all.length == 1 ? 'Course' : 'Courses',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: style.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$withoutTeacher',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: style.strong,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Need a teacher',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: style.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search by name, code or teacher',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(_search.clear),
                  ),
          ),
        ),
        if (keys.length > 1) ...[
          const SizedBox(height: AppSpacing.md - 4),
          ChoiceChipRow<String?>(
            selected: department,
            onSelected: (value) => setState(() => _department = value),
            options: [
              ChoiceOption<String?>(null, 'All · ${all.length}'),
              for (final k in keys)
                ChoiceOption<String?>(k, '$k · ${counts[k]}'),
            ],
          ),
        ],
        if (semesters.length > 1) ...[
          const SizedBox(height: AppSpacing.md - 4),
          ChoiceChipRow<String?>(
            selected: semester,
            onSelected: (value) => setState(() => _semester = value),
            options: [
              const ChoiceOption<String?>(null, 'All'),
              for (final s in semesters) ChoiceOption<String?>(s, s),
            ],
          ),
        ],
        if (department != null) ...[
          const SizedBox(height: AppSpacing.md - 4),
          Text(
            scopedNeedTeacher == 0
                ? '$department · ${scoped.length} ${scoped.length == 1 ? 'course' : 'courses'}, every course has a teacher'
                : '$department · ${scoped.length} ${scoped.length == 1 ? 'course' : 'courses'}, $scopedNeedTeacher ${scopedNeedTeacher == 1 ? 'needs' : 'need'} a teacher',
            style: theme.textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        if (shown.isEmpty)
          EmptyState(
            icon: Icons.menu_book_outlined,
            title: all.isEmpty ? 'No courses yet' : 'No matches',
            message: all.isEmpty
                ? 'Create your first course and assign a teacher to it.'
                : 'Try a different search, department or semester.',
            actionLabel: all.isEmpty ? 'New course' : null,
            onAction: all.isEmpty
                ? () => context.push('/admin/courses/new')
                : null,
          )
        else
          for (var i = 0; i < shown.length; i++) ...[
            Reveal(
              key: ValueKey(shown[i].id),
              delay: Duration(milliseconds: (i < 8 ? i : 8) * 40),
              child: _CourseCard(
                course: shown[i],
                onTap: () => context.push('/admin/courses/${shown[i].id}/edit'),
                onAssign: () => _assignTeacher(shown[i]),
              ),
            ),
            const SizedBox(height: AppSpacing.md - 4),
          ],
      ],
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.course,
    required this.onTap,
    required this.onAssign,
  });

  final MasterCourse course;
  final VoidCallback onTap;
  final VoidCallback onAssign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  course.code.toUpperCase(),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              if (!course.isActive)
                const StatusBadge(
                  label: 'Inactive',
                  tone: BadgeTone.neutral,
                  icon: Icons.pause_circle_outline,
                )
              else
                StatusBadge(
                  label: course.semester,
                  tone: BadgeTone.info,
                  icon: Icons.calendar_month_outlined,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(course.name, style: theme.textTheme.titleMedium),
          if (course.department.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(course.department, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: AppSpacing.md - 4),
          Row(
            children: [
              Icon(
                Icons.person_outline,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: course.teacherId == null
                    ? const Align(
                        alignment: Alignment.centerLeft,
                        child: StatusBadge(
                          label: 'No teacher assigned',
                          tone: BadgeTone.warning,
                          icon: Icons.person_add_alt_outlined,
                        ),
                      )
                    : Text(
                        course.teacherName.isEmpty
                            ? 'Teacher assigned'
                            : course.teacherName,
                        style: theme.textTheme.bodyMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
              ),
              TextButton(
                onPressed: onAssign,
                child: Text(course.teacherId == null ? 'Assign' : 'Change'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(Icons.schedule, size: 18, color: scheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  course.room.isEmpty
                      ? course.scheduleLabel
                      : '${course.scheduleLabel} · ${course.room}',
                  style: theme.textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
