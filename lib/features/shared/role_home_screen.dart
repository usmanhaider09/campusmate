import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/hero_colors.dart';
import '../../core/widgets/widgets.dart';
import '../../services/firebase_providers.dart';
import '../auth/auth_controller.dart';

/// One tile on a role's home screen. Leave [onTap] null for "coming soon".
class RoleAction {
  const RoleAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
}

final _universityNameProvider = StreamProvider.autoDispose
    .family<String?, String?>((ref, id) {
      if (id == null) return Stream.value(null);
      return ref
          .watch(firestoreProvider)
          .collection('universities')
          .doc(id)
          .snapshots()
          .map((s) => s.data()?['name'] as String?);
    });

/// Home screen shared by the Teacher and University Admin roles.
class RoleHomeScreen extends ConsumerWidget {
  const RoleHomeScreen({
    super.key,
    required this.subtitle,
    required this.actions,
  });

  final String subtitle;
  final List<RoleAction> actions;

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
    final hero = HeroColors.of(context);
    final user = ref.watch(authControllerProvider).user;
    final universityName = ref
        .watch(_universityNameProvider(user?.universityId))
        .value;

    final fullName = (user?.name ?? '').trim();
    final firstName = fullName.isEmpty ? 'there' : fullName.split(' ').first;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => _signOut(context, ref),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md + 4),
        children: [
          Reveal(
            child: AppCard(
              color: hero.background,
              padding: const EdgeInsets.all(AppSpacing.lg - 2),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hello, $firstName',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: hero.ink,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      universityName ?? ' ',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: hero.muted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md - 4),
                    StatusBadge(
                      label: user?.role.label ?? '',
                      tone: BadgeTone.neutral,
                      icon: Icons.verified_user_outlined,
                    ),
                    const SizedBox(height: AppSpacing.md - 4),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: hero.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('What you can do', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md - 4),
          for (var i = 0; i < actions.length; i++) ...[
            Reveal(
              delay: Duration(milliseconds: 80 + i * 60),
              child: _ActionTile(action: actions[i]),
            ),
            const SizedBox(height: AppSpacing.md - 4),
          ],
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.action});

  final RoleAction action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final enabled = action.onTap != null;

    return AppCard(
      onTap: action.onTap,
      child: Row(
        children: [
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: enabled ? 0.12 : 0.06),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              action.icon,
              color: enabled ? scheme.primary : scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(action.title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(action.subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          if (enabled)
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant)
          else
            const StatusBadge(
              label: 'Coming soon',
              tone: BadgeTone.neutral,
              icon: Icons.schedule,
            ),
        ],
      ),
    );
  }
}
