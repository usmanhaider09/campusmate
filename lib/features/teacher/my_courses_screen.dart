import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/master_course.dart';
import 'teacher_providers.dart';

/// The courses assigned to the signed-in teacher.
class MyCoursesScreen extends ConsumerWidget {
  const MyCoursesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courses = ref.watch(myCoursesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My courses')),
      body: courses.when(
        loading: () => const LoadingIndicator(),
        error: (error, stack) => const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load your courses",
          message: 'Check your connection, and that the latest firestore.rules are published.',
        ),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.menu_book_outlined,
              title: 'No courses assigned yet',
              message: 'Your university admin assigns courses to you. They will appear here.',
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md + 4,
              AppSpacing.md,
              AppSpacing.md + 4,
              AppSpacing.lg,
            ),
            children: [
              for (var i = 0; i < list.length; i++) ...[
                Reveal(
                  key: ValueKey(list[i].id),
                  delay: Duration(milliseconds: (i < 8 ? i : 8) * 50),
                  child: _MyCourseCard(
                    course: list[i],
                    onTap: () => context.push('/teacher/courses/${list[i].id}'),
                  ),
                ),
                const SizedBox(height: AppSpacing.md - 4),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _MyCourseCard extends StatelessWidget {
  const _MyCourseCard({required this.course, required this.onTap});

  final MasterCourse course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint = AppTints.sky;

    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: tint.background(context),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(Icons.auto_stories_rounded, color: tint.ink(context)),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  course.code.toUpperCase(),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  course.name,
                  style: theme.textTheme.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  '${course.semester} · ${course.scheduleLabel}',
                  style: theme.textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}
