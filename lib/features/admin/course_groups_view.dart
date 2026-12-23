import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/user_role.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/master_course.dart';
import '../../data/models/university.dart';
import '../../data/models/user_profile.dart';
import '../shared/live_university_provider.dart';
import 'admin_providers.dart';

enum CourseGrouping { department, semester }

class _Group {
  _Group(this.label);

  final String label;
  final List<MasterCourse> courses = [];
  int students = 0;
  final Map<String, int> batches = {};
}

/// The university's courses grouped by department or by semester. In the
/// department view it also counts the students of each department. A name a
/// student or course used is matched to the official department list, so
/// "CS" and "Computer Science" are counted together.
class CourseGroupsView extends ConsumerWidget {
  const CourseGroupsView({super.key, required this.grouping});

  final CourseGrouping grouping;

  bool get _byDepartment => grouping == CourseGrouping.department;
  String get _emptyKey => _byDepartment ? 'No department' : 'No semester';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final courses = ref.watch(masterCoursesProvider);
    final usersAsync = _byDepartment
        ? ref.watch(universityUsersProvider)
        : null;
    final people = usersAsync?.value;
    final uni = _byDepartment ? ref.watch(liveUniversityProvider).value : null;

    String resolve(String raw) {
      final t = raw.trim();
      if (t.isEmpty) return _emptyKey;
      return uni?.resolveDepartment(t) ?? t;
    }

    String labelOf(MasterCourse c) {
      if (_byDepartment) return resolve(c.department);
      final t = c.semester.trim();
      return t.isEmpty ? _emptyKey : t;
    }

    return courses.when(
      loading: () => const LoadingIndicator(),
      error: (error, stack) => const EmptyState(
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load courses",
        message: 'Check your connection, and that the latest firestore.rules are published.',
      ),
      data: (list) {
        final students = people == null
            ? const <UserProfile>[]
            : people.where((u) => u.role == UserRole.student).toList();
        final teacherTotal = people == null
            ? 0
            : people.where((u) => u.role == UserRole.teacher).length;
        final showStudents = _byDepartment && people != null;
        final listed = uni?.departments ?? const <Department>[];

        if (list.isEmpty && students.isEmpty && listed.isEmpty) {
          return EmptyState(
            icon: _byDepartment
                ? Icons.apartment_outlined
                : Icons.calendar_today_outlined,
            title: 'No courses yet',
            message: _byDepartment
                ? 'Departments appear here as soon as you add them, create courses, or students join.'
                : 'Semesters appear here as soon as you create courses.',
            actionLabel: 'Add a course',
            onAction: () => context.push('/admin/courses/new'),
          );
        }

        final groups = <String, _Group>{};
        _Group group(String label) =>
            groups.putIfAbsent(normalizeDepartment(label), () => _Group(label));

        // The official departments come first, so they show up even before
        // anyone joins, and their spelling is the one that is displayed.
        for (final d in listed) {
          group(d.name);
        }
        for (final c in list) {
          group(labelOf(c)).courses.add(c);
        }
        if (showStudents) {
          for (final s in students) {
            final g = group(resolve(s.department));
            g.students++;
            final batch = s.batch.trim();
            if (batch.isNotEmpty) {
              g.batches[batch] = (g.batches[batch] ?? 0) + 1;
            }
          }
        }

        final emptyNorm = normalizeDepartment(_emptyKey);
        final keys = groups.keys.toList()
          ..sort((a, b) {
            if (a == emptyNorm) return 1;
            if (b == emptyNorm) return -1;
            return _byDepartment ? a.compareTo(b) : b.compareTo(a);
          });

        final realGroups = groups.keys.where((k) => k != emptyNorm).length;
        final noun = _byDepartment ? 'department' : 'semester';
        final label = realGroups == 1 ? noun : '${noun}s';
        final suspended = students.where((u) => !u.isActive).length;

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          children: [
            if (showStudents) ...[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Whole university',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.md - 4),
                    Row(
                      children: [
                        _TotalStat(value: students.length, label: 'Students'),
                        _TotalStat(value: teacherTotal, label: 'Teachers'),
                        _TotalStat(value: realGroups, label: 'Departments'),
                      ],
                    ),
                    if (suspended > 0) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        '$suspended of the students ${suspended == 1 ? 'is' : 'are'} suspended (still counted).',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md - 4),
            ],
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$realGroups $label · ${list.length} '
                    '${list.length == 1 ? 'course' : 'courses'}',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _byDepartment
                        ? 'Names are matched to your department list, so CS and Computer Science are counted together. Use the pencil icon above to add or change departments.'
                        : 'Taken from the Semester of each course. To use a new semester, pick it when you create or edit a course.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            for (final key in keys) ...[
              _GroupCard(
                group: groups[key]!,
                icon: _byDepartment
                    ? Icons.apartment_outlined
                    : Icons.calendar_today_outlined,
                showSemester: _byDepartment,
                showStudents: showStudents,
              ),
              const SizedBox(height: AppSpacing.md - 4),
            ],
          ],
        );
      },
    );
  }
}

class _TotalStat extends StatelessWidget {
  const _TotalStat({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value', style: theme.textTheme.headlineMedium),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.group,
    required this.icon,
    required this.showSemester,
    required this.showStudents,
  });

  final _Group group;
  final IconData icon;

  /// In the department view each row shows its semester; in the semester
  /// view it shows its department instead.
  final bool showSemester;
  final bool showStudents;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final courses = group.courses;
    final teachers = courses
        .where((c) => c.teacherId != null)
        .map((c) => c.teacherId)
        .toSet()
        .length;

    final parts = <String>[
      if (showStudents)
        '${group.students} ${group.students == 1 ? 'student' : 'students'}',
      '${courses.length} ${courses.length == 1 ? 'course' : 'courses'}',
      '$teachers ${teachers == 1 ? 'teacher' : 'teachers'}',
    ];

    final batchNames = group.batches.keys.toList()..sort();

    return AppCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 4,
          ),
          leading: Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(icon, color: scheme.primary),
          ),
          title: Text(group.label, style: theme.textTheme.titleMedium),
          subtitle: Text(parts.join(' · '), style: theme.textTheme.bodySmall),
          children: [
            if (batchNames.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final b in batchNames)
                        StatusBadge(
                          label: '$b · ${group.batches[b]}',
                          tone: BadgeTone.info,
                        ),
                    ],
                  ),
                ),
              ),
            if (courses.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'No courses here yet.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              )
            else
              for (final c in courses) _row(context, c),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, MasterCourse c) {
    final theme = Theme.of(context);
    final extra = showSemester ? c.semester : c.department;
    final teacher = c.teacherName.isEmpty
        ? 'No teacher assigned'
        : c.teacherName;
    final subtitle = [
      extra.trim(),
      teacher,
    ].where((e) => e.isNotEmpty).join(' · ');

    return InkWell(
      onTap: () => context.push('/admin/courses/${c.id}/edit'),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 10,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${c.code.toUpperCase()} · ${c.name}',
                    style: theme.textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (!c.isActive) ...[
              const SizedBox(width: AppSpacing.sm),
              const StatusBadge(label: 'Inactive'),
            ],
            const SizedBox(width: AppSpacing.xs),
            Icon(
              Icons.chevron_right,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
