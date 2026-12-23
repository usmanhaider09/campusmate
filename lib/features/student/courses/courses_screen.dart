import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/hero_colors.dart';
import '../../../core/utils/format_utils.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/course.dart';
import '../../../data/models/master_course.dart';
import '../university/join_course_sheet.dart';
import '../university/university_course_card.dart';
import '../university/university_providers.dart';
import 'course_card.dart';
import 'course_providers.dart';
import 'semester_sheet.dart';

enum _CourseSort { code, name, credits }

class CoursesScreen extends ConsumerStatefulWidget {
  const CoursesScreen({super.key});

  @override
  ConsumerState<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends ConsumerState<CoursesScreen> {
  final _search = TextEditingController();
  String _query = '';
  _CourseSort _sort = _CourseSort.code;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _addCourse() => context.push('/student/courses/new');

  Future<void> _pickSemester(
    List<Course> all,
    List<MasterCourse> official,
  ) async {
    final counts = <String, int>{};
    for (final c in all) {
      counts[c.semester] = (counts[c.semester] ?? 0) + 1;
    }
    for (final c in official) {
      counts[c.semester] = (counts[c.semester] ?? 0) + 1;
    }
    final picked = await showSemesterSheet(
      context,
      selected: ref.read(selectedSemesterProvider),
      counts: counts,
    );
    if (picked != null) {
      ref.read(selectedSemesterProvider.notifier).select(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final semester = ref.watch(selectedSemesterProvider);
    final coursesAsync = ref.watch(coursesProvider);

    // The joined university courses. If they cannot be loaded the personal
    // courses are still shown.
    final joinedIds = ref.watch(myCourseIdsProvider).value ?? const <String>{};
    final catalogue =
        ref.watch(universityCoursesProvider).value ?? const <MasterCourse>[];
    final official = catalogue
        .where((c) => joinedIds.contains(c.id) && c.isActive)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My courses'),
        actions: [
          IconButton(
            tooltip: 'Join with code',
            icon: const Icon(Icons.key_outlined),
            onPressed: () => showJoinCourseSheet(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCourse,
        icon: const Icon(Icons.add),
        label: const Text('Add course'),
      ),
      body: coursesAsync.when(
        loading: () => const LoadingIndicator(message: 'Loading your courses…'),
        error: (error, stack) => EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load your courses",
          message: 'Check your connection, and that the latest firestore.rules are published.',
          actionLabel: 'Try again',
          onAction: () => ref.invalidate(coursesProvider),
        ),
        data: (all) => _buildBody(all, official, semester),
      ),
    );
  }

  bool _matches(String q, List<String> fields) {
    if (q.isEmpty) return true;
    return fields.any((f) => f.toLowerCase().contains(q));
  }

  Widget _buildBody(
    List<Course> all,
    List<MasterCourse> official,
    String semester,
  ) {
    final officialInSem = official
        .where((c) => c.semester == semester)
        .toList();
    final personalInSem = all.where((c) => c.semester == semester).toList();
    final ownUniversity = personalInSem.where((c) => !c.isSelfStudy).toList();
    final selfStudyInSem = personalInSem.where((c) => c.isSelfStudy).toList();

    final totalInSem = officialInSem.length + personalInSem.length;
    final universityCount = officialInSem.length + ownUniversity.length;

    // A course that is both joined and added by hand is counted once.
    final officialCodes = {for (final c in officialInSem) c.codeKey};
    final credits =
        officialInSem.fold<int>(0, (sum, c) => sum + c.creditHours) +
        ownUniversity
            .where((c) => !officialCodes.contains(c.codeKey))
            .fold<int>(0, (sum, c) => sum + c.creditHours);

    final q = _query.trim().toLowerCase();

    final shownOfficial = officialInSem
        .where((c) => _matches(q, [c.name, c.code, c.teacherName]))
        .toList();
    final shownOwn = ownUniversity
        .where((c) => _matches(q, [c.name, c.code, c.teacher]))
        .toList();
    final shownSelf = selfStudyInSem
        .where((c) => _matches(q, [c.name, c.code, c.teacher]))
        .toList();

    shownOfficial.sort((a, b) {
      switch (_sort) {
        case _CourseSort.code:
          return a.codeKey.compareTo(b.codeKey);
        case _CourseSort.name:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case _CourseSort.credits:
          final byCredits = b.creditHours.compareTo(a.creditHours);
          return byCredits != 0 ? byCredits : a.codeKey.compareTo(b.codeKey);
      }
    });
    int sortCourses(Course a, Course b) {
      switch (_sort) {
        case _CourseSort.code:
          return a.codeKey.compareTo(b.codeKey);
        case _CourseSort.name:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case _CourseSort.credits:
          final byCredits = b.creditHours.compareTo(a.creditHours);
          return byCredits != 0 ? byCredits : a.codeKey.compareTo(b.codeKey);
      }
    }

    shownOwn.sort(sortCourses);
    shownSelf.sort(sortCourses);

    final summaryParts = <String>[
      if (universityCount > 0)
        '${plural(universityCount, 'course')} · ${plural(credits, 'credit hour')}',
      if (selfStudyInSem.isNotEmpty) '${selfStudyInSem.length} self-study',
    ];
    final summary = summaryParts.isEmpty
        ? 'No courses yet'
        : summaryParts.join(' · ');

    final shownCount =
        shownOfficial.length + shownOwn.length + shownSelf.length;

    Widget content;
    if (totalInSem == 0) {
      content = EmptyState(
        icon: Icons.auto_stories_outlined,
        title: 'A new semester starts here',
        message:
            'No courses have been added to $semester yet. Add a course, or tap the key icon at the top to join one with your teacher\'s code.',
        actionLabel: 'Add your first course',
        onAction: _addCourse,
      );
    } else if (shownCount == 0) {
      content = EmptyState(
        icon: Icons.search_off,
        title: 'No matching courses',
        message:
            'We couldn\'t find "${_query.trim()}" in $semester. Your ${plural(totalInSem, 'course')} are still here. Try another name or course code.',
        actionLabel: 'Clear search',
        onAction: () {
          _search.clear();
          setState(() => _query = '');
        },
      );
    } else {
      var n = 0;
      Widget reveal(Object key, Widget child) {
        final delay = Duration(milliseconds: (n < 8 ? n : 8) * 60);
        n++;
        return Reveal(key: ValueKey(key), delay: delay, child: child);
      }

      final items = <Widget>[];
      final universityShown = shownOfficial.length + shownOwn.length;

      if (universityShown > 0) {
        items.add(const SectionHeader(title: 'University courses'));
        for (final c in shownOfficial) {
          items.add(
            reveal(
              'official-${c.id}',
              UniversityCourseCard(
                course: c,
                showBadge: true,
                showSchedule: true,
                onTap: () => context.push('/student/more/university/${c.id}'),
              ),
            ),
          );
          items.add(const SizedBox(height: AppSpacing.md));
        }
        for (final c in shownOwn) {
          items.add(
            reveal(
              c.id,
              CourseCard(
                course: c,
                onTap: () => context.push('/student/courses/${c.id}'),
                onEdit: () => context.push('/student/courses/${c.id}/edit'),
              ),
            ),
          );
          items.add(const SizedBox(height: AppSpacing.md));
        }
      }

      if (shownSelf.isNotEmpty) {
        items.add(const SectionHeader(title: 'Self-study'));
        for (final c in shownSelf) {
          items.add(
            reveal(
              c.id,
              CourseCard(
                course: c,
                onTap: () => context.push('/student/courses/${c.id}'),
                onEdit: () => context.push('/student/courses/${c.id}/edit'),
              ),
            ),
          );
          items.add(const SizedBox(height: AppSpacing.md));
        }
      }

      content = ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          110,
        ),
        children: items,
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md - 4,
          ),
          child: Reveal(
            child: _SemesterHeader(
              label: semester,
              summary: summary,
              onTap: () => _pickSemester(all, official),
            ),
          ),
        ),
        if (totalInSem > 0) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Reveal(
              delay: const Duration(milliseconds: 80),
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
                    hintText: 'Search by name, code or teacher',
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
          ),
          if (totalInSem > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md - 2,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Reveal(
                delay: const Duration(milliseconds: 140),
                child: Row(
                  children: [
                    Text(
                      'Sort by',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    const SizedBox(width: AppSpacing.md - 4),
                    Expanded(
                      child: ChoiceChipRow<_CourseSort>(
                        selected: _sort,
                        onSelected: (v) => setState(() => _sort = v),
                        options: const [
                          ChoiceOption(_CourseSort.code, 'Code'),
                          ChoiceOption(_CourseSort.name, 'Name'),
                          ChoiceOption(_CourseSort.credits, 'Credits'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
        Expanded(child: content),
      ],
    );
  }
}

class _SemesterHeader extends StatelessWidget {
  const _SemesterHeader({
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
    final hero = HeroColors.of(context);

    return AppCard(
      color: hero.background,
      onTap: onTap,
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
            child: Row(
              children: [
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: hero.soft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.calendar_month_outlined, color: hero.ink),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SEMESTER',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: hero.muted,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        label,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: hero.ink,
                        ),
                      ),
                      Text(
                        summary,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: hero.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: hero.soft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.expand_more, color: hero.ink),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
