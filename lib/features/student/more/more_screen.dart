import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/auth_controller.dart';
import '../../shared/user_avatar.dart';
import '../../notifications/notification_providers.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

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
    final scheme = theme.colorScheme;
    final user = ref.watch(authControllerProvider).user;
    final unread = ref.watch(unreadCountProvider);
    final name = (user?.name ?? '').trim();
    final initial = name.isEmpty ? '?' : name[0].toUpperCase();

    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: staggered(
          [
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md + 4),
              onTap: () => context.push('/student/profile'),
              child: Row(
                children: [
                  UserAvatar(
                    initial: initial,
                    size: 60,
                    color: scheme.primary,
                    onColor: scheme.onPrimary,
                    textStyle: theme.textTheme.headlineSmall,
                    shadows: AppShadows.glow(scheme.primary, alpha: 0.30),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.isEmpty ? 'Student' : name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          user?.email ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        StatusBadge(
                          label: user?.role.label ?? 'Student',
                          tone: BadgeTone.info,
                          icon: Icons.verified_user_outlined,
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
            ),
            Text('Tools', style: theme.textTheme.titleLarge),
            _MenuTile(
              icon: Icons.notifications_none_rounded,
              title: 'Notifications',
              subtitle: unread == 0
                  ? 'Deadlines, classes and attendance alerts'
                  : '$unread unread ${unread == 1 ? 'alert' : 'alerts'}',
              badge: unread,
              onTap: () => context.push('/student/notifications'),
            ),
            _MenuTile(
              icon: Icons.calendar_month_outlined,
              title: 'Timetable',
              subtitle: 'Your weekly classes, day and week view',
              onTap: () => context.go('/student/more/timetable'),
            ),
            _MenuTile(
              icon: Icons.event_note_outlined,
              title: 'Exam schedule',
              subtitle: 'Dates, times and rooms of your exams',
              onTap: () => context.go('/student/more/exams'),
            ),
            _MenuTile(
              icon: Icons.school_outlined,
              title: 'University courses',
              subtitle: 'Join with a code, see announcements and assignments',
              onTap: () => context.go('/student/more/university'),
            ),
            _MenuTile(
              icon: Icons.calculate_outlined,
              title: 'GPA calculator',
              subtitle: 'Estimate your semester GPA and CGPA',
              onTap: () => context.go('/student/more/gpa'),
            ),
            Text('Account', style: theme.textTheme.titleLarge),
            _MenuTile(
              icon: Icons.person_outline,
              title: 'Profile',
              subtitle: 'Your details and progress',
              onTap: () => context.push('/student/profile'),
            ),
            _MenuTile(
              icon: Icons.settings_outlined,
              title: 'Settings',
              subtitle: 'Theme, alerts, attendance and data',
              onTap: () => context.push('/student/settings'),
            ),
            _MenuTile(
              icon: Icons.logout,
              title: 'Sign out',
              subtitle: 'You can sign back in at any time',
              onTap: () => _signOut(context, ref),
            ),
            Center(
              child: Text(
                'CampusMate · Student edition',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
          startMs: 40,
          stepMs: 50,
          gap: AppSpacing.md - 4,
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            height: 46,
            width: 46,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: scheme.primary),
          ),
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
          if (badge > 0)
            Container(
              constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
              padding: const EdgeInsets.symmetric(horizontal: 7),
              alignment: Alignment.center,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                color: scheme.error,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                badge > 9 ? '9+' : '$badge',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onError,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}
