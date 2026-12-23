import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'course_groups_view.dart';

/// Students, courses and teachers of each department.
class DepartmentsScreen extends StatelessWidget {
  const DepartmentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Departments'),
        actions: [
          IconButton(
            tooltip: 'Manage the department list',
            icon: const Icon(Icons.edit_note),
            onPressed: () => context.push('/admin/departments/manage'),
          ),
        ],
      ),
      body: const CourseGroupsView(grouping: CourseGrouping.department),
    );
  }
}
