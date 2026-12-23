import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/master_course.dart';
import '../../auth/auth_controller.dart';
import 'join_course_sheet.dart';
import 'university_course_card.dart';
import 'university_providers.dart';

/// The university courses this student joined with a teacher's join code.
class UniversityCoursesScreen extends ConsumerWidget {
  const UniversityCoursesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = ref.watch(myCourseIdsProvider);
    final courses = ref.watch(universityCoursesProvider);
    final hasUniversity =
        ref.watch(authControllerProvider).user?.universityId != null;

    return Scaffold(
      appBar: AppBar(title: const Text('University courses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showJoinCourseSheet(context),
        icon: const Icon(Icons.key_outlined),
        label: const Text('Join a course'),
      ),
      body: !hasUniversity
          ? const EmptyState(
              icon: Icons.apartment_outlined,
              title: 'Choose your university first',
              message: 'Add your university in your profile to join courses.',
            )
          : (ids.hasError || courses.hasError)
          ? const EmptyState(
              icon: Icons.cloud_off_outlined,
              title: "Couldn't load your courses",
              message:
                  'Check your connection, and that the latest firestore.rules are published.',
            )
          : (!ids.hasValue || !courses.hasValue)
          ? const LoadingIndicator()
          : _body(context, ids.value!, courses.value!),
    );
  }

  Widget _body(BuildContext context, Set<String> ids, List<MasterCourse> all) {
    final joined = all.where((c) => ids.contains(c.id) && c.isActive).toList();

    if (joined.isEmpty) {
      return EmptyState(
        icon: Icons.menu_book_outlined,
        title: 'No university courses yet',
        message:
            'Ask your teacher for the 6-character join code, then tap Join a course. Announcements and assignments will appear here.',
        actionLabel: 'Join a course',
        onAction: () => showJoinCourseSheet(context),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md + 4,
        AppSpacing.md,
        AppSpacing.md + 4,
        96,
      ),
      children: [
        for (var i = 0; i < joined.length; i++) ...[
          Reveal(
            key: ValueKey(joined[i].id),
            delay: Duration(milliseconds: (i < 8 ? i : 8) * 50),
            child: UniversityCourseCard(
              course: joined[i],
              onTap: () =>
                  context.push('/student/more/university/${joined[i].id}'),
            ),
          ),
          const SizedBox(height: AppSpacing.md - 4),
        ],
      ],
    );
  }
}