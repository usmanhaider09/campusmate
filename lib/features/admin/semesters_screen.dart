import 'package:flutter/material.dart';

import 'course_groups_view.dart';

/// Courses of the university grouped by semester.
class SemestersScreen extends StatelessWidget {
  const SemestersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Semesters')),
      body: const CourseGroupsView(grouping: CourseGrouping.semester),
    );
  }
}
