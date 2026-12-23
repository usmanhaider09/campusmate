import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/official_reminder_plan.dart';
import '../../services/notifications/official_reminder_sync.dart';
import '../../services/preferences_provider.dart';
import '../auth/auth_controller.dart';
import '../student/assignments/official_tasks_provider.dart';
import 'notification_providers.dart';

/// Watching this keeps the phone's reminders for teacher assignments in
/// step with the data. It follows the "Assignments" switch in the
/// notification settings, and clears the reminders on sign out.
final officialReminderSyncProvider = Provider<void>((ref) {
  final uid = ref.watch(authControllerProvider.select((s) => s.user?.uid));
  final enabled = ref.watch(
    notificationPrefsProvider.select((p) => p.assignments),
  );
  final sync = OfficialReminderSync(ref.watch(sharedPreferencesProvider));

  if (uid == null || !enabled) {
    unawaited(sync.cancelAll());
    return;
  }
  if (!ref.watch(officialTasksReadyProvider)) return;

  final tasks = ref.watch(officialTasksProvider);
  unawaited(sync.sync(planOfficialReminders(tasks, DateTime.now())));
});
