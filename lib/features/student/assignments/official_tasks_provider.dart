import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/official_task.dart';
import '../../../data/models/master_course.dart';
import '../../shared/assessment_providers.dart';
import '../../teacher/teacher_providers.dart';
import '../courses/schedule_providers.dart';
import '../university/university_providers.dart';

/// The official assignments of every university course this student joined,
/// each with the student's own hand-in. If something cannot be loaded the
/// personal tasks still work; an assignment appears once its hand-in status
/// is known, so nobody sees a wrong "not submitted" for a moment.
final officialTasksProvider = Provider.autoDispose<List<OfficialTask>>((ref) {
  final ids = ref.watch(myCourseIdsProvider).value ?? const <String>{};

  final catalogue =
      ref.watch(universityCoursesProvider).value ?? const <MasterCourse>[];

  final out = <OfficialTask>[];

  for (final course in catalogue) {
    if (!ids.contains(course.id) || !course.isActive) continue;

    final assignments =
        ref.watch(courseAssignmentsProvider(course.id)).value ?? const [];

    final colorValue = course.toScheduleCourse().colorValue;

    for (final a in assignments) {
      final sub = ref.watch(
        mySubmissionProvider((courseId: course.id, assignmentId: a.id)),
      );

      if (!sub.hasValue) continue;

      out.add(
        OfficialTask(
          courseId: course.id,
          courseCode: course.code,
          courseName: course.name,
          colorValue: colorValue,
          assignment: a,
          submission: sub.value,
        ),
      );
    }
  }

  return out;
});

/// True once everything the official tasks depend on has loaded. Phone
/// reminders are only changed then, so they are never cancelled just because
/// data is still loading or the phone is offline.
final officialTasksReadyProvider = Provider.autoDispose<bool>((ref) {
  final ids = ref.watch(myCourseIdsProvider);
  final catalogue = ref.watch(universityCoursesProvider);

  if (!ids.hasValue || !catalogue.hasValue) return false;

  for (final course in catalogue.value!) {
    if (!ids.value!.contains(course.id) || !course.isActive) continue;

    final assignments = ref.watch(courseAssignmentsProvider(course.id));

    if (!assignments.hasValue) return false;

    for (final a in assignments.value!) {
      final sub = ref.watch(
        mySubmissionProvider((courseId: course.id, assignmentId: a.id)),
      );

      if (!sub.hasValue) return false;
    }
  }

  return true;
});
