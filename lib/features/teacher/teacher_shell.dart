import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../shared/role_home_screen.dart';

/// Home of a Teacher.
class TeacherHomeScreen extends StatelessWidget {
  const TeacherHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void openCourses() => context.push('/teacher/courses');

    return RoleHomeScreen(
      subtitle: 'Your classes, assignments and announcements live here.',
      actions: [
        RoleAction(
          icon: Icons.menu_book_outlined,
          title: 'My courses',
          subtitle: 'Courses your university admin assigned to you',
          onTap: openCourses,
        ),
        RoleAction(
          icon: Icons.assignment_outlined,
          title: 'Publish assignments',
          subtitle: 'Choose a course, then publish work for its students',
          onTap: openCourses,
        ),
        RoleAction(
          icon: Icons.campaign_outlined,
          title: 'Announcements',
          subtitle: 'Choose a course, then share news with it',
          onTap: openCourses,
        ),
        RoleAction(
          icon: Icons.fact_check_outlined,
          title: 'Attendance and grades',
          subtitle: 'Choose a course, then mark attendance and enter grades',
          onTap: openCourses,
        ),
      ],
    );
  }
}
