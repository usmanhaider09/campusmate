import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../shared/role_home_screen.dart';

/// Home of a University Admin.
class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RoleHomeScreen(
      subtitle: 'Manage your university: teachers, courses, exams and users.',
      actions: [
        RoleAction(
          icon: Icons.person_add_alt_1_outlined,
          title: 'Invite teachers',
          subtitle: 'Give a teacher access with their email address',
          onTap: () => context.push('/admin/invites'),
        ),
        RoleAction(
          icon: Icons.groups_outlined,
          title: 'Users',
          subtitle: 'See students and teachers, suspend or activate accounts',
          onTap: () => context.push('/admin/users'),
        ),
        RoleAction(
          icon: Icons.menu_book_outlined,
          title: 'Courses',
          subtitle: 'Create university courses and assign teachers',
          onTap: () => context.push('/admin/courses'),
        ),
        RoleAction(
          icon: Icons.event_note_outlined,
          title: 'Exam schedule',
          subtitle: 'Set exam dates, times and rooms for your courses',
          onTap: () => context.push('/admin/exams'),
        ),
        RoleAction(
          icon: Icons.apartment_outlined,
          title: 'Departments',
          subtitle: 'Students, courses and teachers of each department',
          onTap: () => context.push('/admin/departments'),
        ),
        RoleAction(
          icon: Icons.calendar_today_outlined,
          title: 'Semesters',
          subtitle: 'See your courses and teachers by semester',
          onTap: () => context.push('/admin/semesters'),
        ),
      ],
    );
  }
}
