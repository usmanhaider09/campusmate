import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_config.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/data_export.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/app_notification.dart';
import '../../data/models/assignment.dart';
import '../../data/models/course.dart';
import '../../data/repositories/account_data_repository.dart';
import '../../services/notifications/notification_service.dart';
import '../auth/auth_controller.dart';
import '../notifications/notification_providers.dart';
import '../student/assignments/assignment_providers.dart';
import '../student/attendance/attendance_providers.dart';
import '../student/attendance/attendance_widgets.dart';
import '../student/courses/course_providers.dart';
import '../student/courses/semester_sheet.dart';
import '../student/gpa/gpa_providers.dart';
import '../student/gpa/gpa_sheets.dart';
import 'settings_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final user = ref.read(authControllerProvider).user;
    final courses = ref.read(coursesProvider).value;
    final assignments = ref.read(assignmentsProvider).value;
    final attendance = ref.read(attendanceProvider).value;
    final grades = ref.read(gradesProvider).value;

    if (user == null ||
        courses == null ||
        assignments == null ||
        attendance == null ||
        grades == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Still loading. Try again in a moment.')),
      );
      return;
    }

    final json = buildExportJson(
      profile: user,
      courses: courses,
      assignments: assignments,
      attendance: attendance,
      grades: grades,
      exportedAt: DateTime.now(),
    );
    await Clipboard.setData(ClipboardData(text: json));
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Copied ${courses.length} courses, ${assignments.length} assignments, ${attendance.length} attendance records and ${grades.length} grades. Paste it into a note or email to keep a backup.',
        ),
      ),
    );
  }

  Future<void> _deleteAll(BuildContext context, WidgetRef ref) async {
    final first = await showConfirmDialog(
      context,
      title: 'Delete all your academic data?',
      message: 'This removes your courses, assignments, attendance records and grades from this account and from the cloud. Your account stays. Copy your data first if you want a backup.',
      confirmLabel: 'Continue',
      destructive: true,
    );
    if (!first || !context.mounted) return;

    final typed = await showDialog<bool>(
      context: context,
      builder: (_) => const _TypedConfirmDialog(),
    );
    if (typed != true || !context.mounted) return;

    final container = ProviderScope.containerOf(context);
    final messenger = ScaffoldMessenger.of(context);
    final uid = container.read(authControllerProvider).user?.uid;
    if (uid == null) return;

    try {
      final assignments =
          container.read(assignmentsProvider).value ?? const <Assignment>[];
      for (final a in assignments) {
        await NotificationService.instance.cancel(a.notificationId);
      }
      await container
          .read(accountDataRepositoryProvider)
          .deleteAllAcademicData(uid);
      messenger.showSnackBar(
        const SnackBar(content: Text('All your academic data was deleted.')),
      );
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Sign out of CampusMate?',
      message: 'You can sign back in at any time.',
      confirmLabel: 'Sign out',
    );
    if (ok) await ref.read(authControllerProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final themeMode = ref.watch(themeModeProvider);
    final semester = ref.watch(selectedSemesterProvider);
    final threshold = ref.watch(attendanceThresholdProvider);
    final scale = ref.watch(gradingScaleProvider);
    final prefs = ref.watch(notificationPrefsProvider);
    final permission = ref.watch(devicePermissionProvider).value;
    final courses = ref.watch(coursesProvider).value ?? const <Course>[];

    final counts = <String, int>{};
    for (final c in courses) {
      counts[c.semester] = (counts[c.semester] ?? 0) + 1;
    }

    final notifier = ref.read(notificationPrefsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.xl,
        ),
        children: staggered(
          [
            _Section(
              title: 'Appearance',
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Theme', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 4),
                      Text(
                        'System follows your phone. Your choice is remembered.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      ChoiceChipRow<ThemeMode>(
                        selected: themeMode,
                        onSelected: (v) =>
                            ref.read(themeModeProvider.notifier).set(v),
                        options: const [
                          ChoiceOption(ThemeMode.system, 'System'),
                          ChoiceOption(ThemeMode.light, 'Light'),
                          ChoiceOption(ThemeMode.dark, 'Dark'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _Section(
              title: 'Academic',
              children: [
                _SettingRow(
                  icon: Icons.calendar_month_outlined,
                  title: 'Current semester',
                  subtitle: semester,
                  onTap: () async {
                    final picked = await showSemesterSheet(
                      context,
                      selected: semester,
                      counts: counts,
                    );
                    if (picked != null) {
                      ref
                          .read(selectedSemesterProvider.notifier)
                          .select(picked);
                    }
                  },
                ),
                _SettingRow(
                  icon: Icons.flag_outlined,
                  title: 'Minimum attendance',
                  subtitle: '$threshold% per course',
                  onTap: () => showThresholdSheet(context),
                ),
                _SettingRow(
                  icon: Icons.grading_outlined,
                  title: 'Grading scale',
                  subtitle: scale.name,
                  onTap: () => showScaleSheet(context),
                ),
              ],
            ),
            _Section(
              title: 'Notifications',
              children: [
                _SwitchRow(
                  icon: Icons.assignment_outlined,
                  title: 'Assignments & deadlines',
                  subtitle: 'Overdue and due-soon alerts',
                  value: prefs.assignments,
                  onChanged: (v) =>
                      notifier.set(NotificationCategory.assignments, v),
                ),
                _SwitchRow(
                  icon: Icons.school_outlined,
                  title: 'Classes',
                  subtitle: 'Classes starting within the hour',
                  value: prefs.classes,
                  onChanged: (v) =>
                      notifier.set(NotificationCategory.classes, v),
                ),
                _SwitchRow(
                  icon: Icons.fact_check_outlined,
                  title: 'Attendance warnings',
                  subtitle: 'When a course is at risk or below the minimum',
                  value: prefs.attendance,
                  onChanged: (v) =>
                      notifier.set(NotificationCategory.attendance, v),
                ),
                _DeviceRow(
                  permission: permission,
                  onAllow: () async {
                    final ok = await NotificationService.instance
                        .requestPermission();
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
                ),
              ],
            ),
            _Section(
              title: 'Data & privacy',
              children: [
                _SettingRow(
                  icon: Icons.copy_all_outlined,
                  title: 'Copy my data',
                  subtitle: 'A backup of your records, as text (JSON)',
                  onTap: () => _export(context, ref),
                ),
                _SettingRow(
                  icon: Icons.delete_forever_outlined,
                  title: 'Delete my academic data',
                  subtitle: 'Courses, assignments, attendance and grades',
                  danger: true,
                  onTap: () => _deleteAll(context, ref),
                ),
              ],
            ),
            _Section(
              title: 'About',
              children: [
                _SettingRow(
                  icon: Icons.info_outline,
                  title: '${AppConfig.appName} ${AppConfig.version}',
                  subtitle: AppConfig.tagline,
                ),
                _SettingRow(
                  icon: Icons.logout,
                  title: 'Sign out',
                  subtitle: 'You can sign back in at any time',
                  onTap: () => _signOut(context, ref),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'Your academic records are private to your account. GPA numbers are planning estimates, not official results.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
          startMs: 40,
          stepMs: 55,
          gap: AppSpacing.md,
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.2),
          ),
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: 68,
                    color: theme.colorScheme.outline.withValues(alpha: 0.6),
                  ),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _IconBox extends StatelessWidget {
  const _IconBox({required this.icon, this.danger = false});

  final IconData icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = danger ? scheme.error : scheme.primary;
    return Container(
      height: 40,
      width: 40,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 21, color: color),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            _IconBox(icon: icon, danger: danger),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: danger ? scheme.error : null,
                    ),
                  ),
                  Text(subtitle, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            if (onTap != null)
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      toggled: value,
      label: title,
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              _IconBox(icon: icon),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleSmall),
                    Text(subtitle, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeviceRow extends StatelessWidget {
  const _DeviceRow({required this.permission, required this.onAllow});

  final bool? permission;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (permission == false) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.notifications_off_outlined, color: scheme.error),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Device notifications are off',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.error,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              "Assignment reminders won't ring on your phone, but alerts still appear in the app.",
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

    final on = permission == true;
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(
            on ? Icons.notifications_active_outlined : Icons.info_outline,
            color: on ? scheme.primary : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              on
                  ? 'Device notifications are on. Assignment reminders will ring on this phone.'
                  : 'Device reminders for assignments work on Android and iOS.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks the student to type DELETE before anything is erased.
class _TypedConfirmDialog extends StatefulWidget {
  const _TypedConfirmDialog();

  @override
  State<_TypedConfirmDialog> createState() => _TypedConfirmDialogState();
}

class _TypedConfirmDialogState extends State<_TypedConfirmDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final matches = _controller.text.trim().toUpperCase() == 'DELETE';

    return AlertDialog(
      title: const Text('Type DELETE to confirm'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "This permanently deletes your courses, assignments, attendance records and grades. It can't be undone.",
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(hintText: 'DELETE'),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 44),
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: matches ? () => Navigator.of(context).pop(true) : null,
          child: const Text('Delete everything'),
        ),
      ],
    );
  }
}
