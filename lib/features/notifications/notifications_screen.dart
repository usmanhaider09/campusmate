import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/utils/attendance_calculator.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/app_notification.dart';
import '../../services/notifications/notification_service.dart';
import '../student/assignments/assignment_providers.dart';
import '../student/attendance/attendance_providers.dart';
import '../student/attendance/attendance_widgets.dart';
import '../student/courses/course_providers.dart';
import 'notification_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  Future<void> _clearAll(
    BuildContext context,
    List<AppNotification> items,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Clear all notifications?',
      message: 'They will disappear from this list. New alerts still appear when something needs your attention.',
      confirmLabel: 'Clear all',
      destructive: true,
    );
    if (!ok || !context.mounted) return;

    final container = ProviderScope.containerOf(context);
    final messenger = ScaffoldMessenger.of(context);
    final ids = items.map((n) => n.id).toList();
    await container.read(notificationStateProvider.notifier).clear(ids);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Notifications cleared'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () =>
                container.read(notificationStateProvider.notifier).restore(ids),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(visibleNotificationsProvider);
    final state = ref.watch(notificationStateProvider);
    final prefs = ref.watch(notificationPrefsProvider);
    final permission = ref.watch(devicePermissionProvider).value;

    final assignmentsAsync = ref.watch(assignmentsProvider);
    final coursesAsync = ref.watch(coursesProvider);
    final attendanceAsync = ref.watch(attendanceProvider);
    final hasError =
        assignmentsAsync.hasError ||
        coursesAsync.hasError ||
        attendanceAsync.hasError;
    final ready =
        assignmentsAsync.hasValue &&
        coursesAsync.hasValue &&
        attendanceAsync.hasValue;

    final unread = items.where((n) => !state.isRead(n.id)).length;

    Widget body;
    if (hasError) {
      body = EmptyState(
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load your alerts",
        message: 'Check your connection, and that the latest firestore.rules are published.',
        actionLabel: 'Try again',
        onAction: () {
          ref.invalidate(assignmentsProvider);
          ref.invalidate(coursesProvider);
          ref.invalidate(attendanceProvider);
        },
      );
    } else if (!ready) {
      body = const LoadingIndicator(message: 'Checking your semester…');
    } else {
      body = _List(
        items: items,
        state: state,
        unread: unread,
        allOff: prefs.allOff,
        showPermissionBanner: permission == false,
        onAllow: () async {
          final ok = await NotificationService.instance.requestPermission();
          ref.invalidate(devicePermissionProvider);
          if (!ok && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  "Turn notifications on for CampusMate in your phone's Settings.",
                ),
              ),
            );
          }
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (items.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: 'More actions',
              onSelected: (v) {
                if (v == 'read') {
                  ref
                      .read(notificationStateProvider.notifier)
                      .markRead(items.map((n) => n.id));
                } else {
                  _clearAll(context, items);
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'read',
                  enabled: unread > 0,
                  child: const Text('Mark all as read'),
                ),
                const PopupMenuItem(value: 'clear', child: Text('Clear all')),
              ],
            ),
        ],
      ),
      body: body,
    );
  }
}

class _List extends ConsumerWidget {
  const _List({
    required this.items,
    required this.state,
    required this.unread,
    required this.allOff,
    required this.showPermissionBanner,
    required this.onAllow,
  });

  final List<AppNotification> items;
  final NotificationStateData state;
  final int unread;
  final bool allOff;
  final bool showPermissionBanner;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    if (items.isEmpty) {
      return Column(
        children: [
          if (showPermissionBanner)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: _PermissionBanner(onAllow: onAllow),
            ),
          Expanded(
            child: allOff
                ? EmptyState(
                    icon: Icons.notifications_off_outlined,
                    title: 'All alerts are turned off',
                    message: 'Turn on assignments, classes or attendance alerts in Settings to see them here.',
                    actionLabel: 'Open settings',
                    onAction: () => context.push('/student/settings'),
                  )
                : const EmptyState(
                    icon: Icons.celebration_outlined,
                    title: "You're all caught up",
                    message: 'Nothing needs your attention right now. Deadlines, classes and attendance warnings appear here.',
                  ),
          ),
        ],
      );
    }

    final urgent = items.where((n) => n.isUrgent).toList();
    final soon = items.where((n) => !n.isUrgent).toList();

    final children = <Widget>[
      if (showPermissionBanner) _PermissionBanner(onAllow: onAllow),
      Text(
        unread == 0
            ? 'Everything is read'
            : '$unread unread ${unread == 1 ? 'alert' : 'alerts'}',
        style: theme.textTheme.labelLarge,
      ),
    ];

    var index = 0;
    void addGroup(String title, List<AppNotification> group) {
      if (group.isEmpty) return;
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Text(title, style: theme.textTheme.titleLarge),
        ),
      );
      for (final n in group) {
        final delay = (index < 8 ? index : 8) * 55;
        index++;
        children.add(
          Reveal(
            key: ValueKey('r_${n.id}'),
            delay: Duration(milliseconds: delay),
            child: _Tile(notification: n, unread: !state.isRead(n.id)),
          ),
        );
      }
    }

    addGroup('Needs attention', urgent);
    addGroup('Coming up', soon);

    children.add(
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          'Swipe an alert left to clear it. Alerts are built from your courses, assignments and attendance, so they always match your latest data.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ),
    );

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xl,
      ),
      itemCount: children.length,
      separatorBuilder: (context, i) =>
          const SizedBox(height: AppSpacing.md - 4),
      itemBuilder: (context, i) => children[i],
    );
  }
}

class _PermissionBanner extends StatelessWidget {
  const _PermissionBanner({required this.onAllow});

  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final warning = levelColor(context, AttendanceLevel.warning);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.md + 2),
        border: Border.all(color: warning.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.notifications_off_outlined, color: warning),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Device notifications are off',
                  style: theme.textTheme.titleSmall?.copyWith(color: warning),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            "Assignment reminders won't ring on your phone. Your alerts are still visible here in the app.",
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          AppButton(
            label: 'Allow notifications',
            variant: AppButtonVariant.secondary,
            expand: false,
            onPressed: onAllow,
          ),
        ],
      ),
    );
  }
}

(String, IconData, Color) _style(BuildContext context, NotificationKind kind) {
  return switch (kind) {
    NotificationKind.assignmentOverdue => (
      'OVERDUE',
      Icons.error_outline,
      levelColor(context, AttendanceLevel.critical),
    ),
    NotificationKind.assignmentDue => (
      'DUE SOON',
      Icons.event_outlined,
      levelColor(context, AttendanceLevel.warning),
    ),
    NotificationKind.classSoon => (
      'CLASS',
      Icons.school_outlined,
      Theme.of(context).colorScheme.primary,
    ),
    NotificationKind.attendanceCritical => (
      'ATTENDANCE',
      Icons.fact_check_outlined,
      levelColor(context, AttendanceLevel.critical),
    ),
    NotificationKind.attendanceWarning => (
      'ATTENDANCE',
      Icons.fact_check_outlined,
      levelColor(context, AttendanceLevel.warning),
    ),
  };
}

class _Tile extends ConsumerWidget {
  const _Tile({required this.notification, required this.unread});

  final AppNotification notification;
  final bool unread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final n = notification;
    final (label, icon, color) = _style(context, n.kind);

    return Dismissible(
      key: ValueKey('d_${n.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: scheme.error.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppRadius.lg + 4),
        ),
        child: Icon(Icons.delete_outline, color: scheme.error),
      ),
      onDismissed: (_) {
        final container = ProviderScope.containerOf(context);
        final messenger = ScaffoldMessenger.of(context);
        container.read(notificationStateProvider.notifier).clear([n.id]);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: const Text('Notification cleared'),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () => container
                    .read(notificationStateProvider.notifier)
                    .restore([n.id]),
              ),
            ),
          );
      },
      child: Semantics(
        label:
            '${unread ? 'Unread. ' : ''}$label. ${n.title}. ${n.message}. ${n.whenLabel}',
        button: true,
        excludeSemantics: true,
        child: AppCard(
          padding: const EdgeInsets.all(14),
          onTap: () {
            ref.read(notificationStateProvider.notifier).markRead([n.id]);
            context.push(n.route);
          },
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 44,
                width: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      n.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
                        color: unread
                            ? scheme.onSurface
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      n.message,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(n.whenLabel, style: theme.textTheme.labelSmall),
                  ],
                ),
              ),
              if (unread)
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 4),
                  child: Container(
                    height: 10,
                    width: 10,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
