import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/assignment.dart';
import '../../../data/models/course.dart';
import '../../../data/repositories/assignment_repository.dart';
import '../../../services/notifications/notification_service.dart';
import '../../auth/auth_controller.dart';
import '../courses/course_providers.dart';
import 'assignment_providers.dart';

/// Cancels the old device reminder and, if the assignment still needs
/// one, schedules a fresh one.
Future<ReminderResult> syncAssignmentReminder(
  Assignment a, {
  required String courseCode,
}) async {
  final service = NotificationService.instance;
  await service.cancel(a.notificationId);

  final at = a.reminderAt;
  if (a.isCompleted || at == null || !at.isAfter(DateTime.now())) {
    return ReminderResult.notRequested;
  }
  final prefix = courseCode.isEmpty ? '' : '$courseCode · ';
  return service.scheduleReminder(
    id: a.notificationId,
    title: a.title,
    body: '${prefix}Due ${formatShortDate(a.dueAt)} at ${formatTime(a.dueAt)}',
    when: at,
  );
}

String courseCodeFor(ProviderContainer container, String courseId) {
  final list = container.read(coursesProvider).value ?? const <Course>[];
  for (final course in list) {
    if (course.id == courseId) return course.code.toUpperCase();
  }
  return '';
}

/// Marks an assignment done / pending, with an Undo option.
Future<void> setAssignmentDone(BuildContext context, Assignment a, bool done) {
  return _apply(
    ProviderScope.containerOf(context),
    ScaffoldMessenger.of(context),
    a,
    done,
    allowUndo: true,
  );
}

Future<void> _apply(
  ProviderContainer container,
  ScaffoldMessengerState messenger,
  Assignment a,
  bool done, {
  required bool allowUndo,
}) async {
  final uid = container.read(authControllerProvider).user?.uid;
  if (uid == null) return;
  try {
    await container
        .read(assignmentRepositoryProvider)
        .setCompleted(uid, a.id, done);
    await syncAssignmentReminder(
      a.withCompleted(done),
      courseCode: courseCodeFor(container, a.courseId),
    );
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(done ? 'Marked as done' : 'Moved back to pending'),
        action: allowUndo
            ? SnackBarAction(
                label: 'Undo',
                onPressed: () => _apply(
                  container,
                  messenger,
                  a,
                  a.isCompleted,
                  allowUndo: false,
                ),
              )
            : null,
      ),
    );
  } on AppException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  }
}

/// Asks for confirmation, then deletes the assignment and its reminder.
/// Returns true if it was deleted.
Future<bool> deleteAssignmentWithConfirm(
  BuildContext context,
  Assignment a,
) async {
  final ok = await showConfirmDialog(
    context,
    title: 'Delete this assignment?',
    message:
        '"${a.title}" will be permanently deleted along with its reminder. This can\'t be undone.',
    confirmLabel: 'Delete',
    destructive: true,
  );
  if (!ok || !context.mounted) return false;

  final container = ProviderScope.containerOf(context);
  final messenger = ScaffoldMessenger.of(context);
  final uid = container.read(authControllerProvider).user?.uid;
  if (uid == null) return false;

  try {
    await container.read(assignmentRepositoryProvider).delete(uid, a.id);
    await NotificationService.instance.cancel(a.notificationId);
    messenger.showSnackBar(const SnackBar(content: Text('Assignment deleted')));
    return true;
  } on AppException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
    return false;
  }
}

/// Used by screens that only need the live list.
List<Assignment> assignmentsOf(WidgetRef ref) =>
    ref.watch(assignmentsProvider).value ?? const <Assignment>[];
