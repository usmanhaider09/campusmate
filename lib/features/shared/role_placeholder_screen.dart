import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../auth/auth_controller.dart';

class RolePlaceholderScreen extends ConsumerWidget {
  const RolePlaceholderScreen({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () =>
                ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                StatusBadge(
                  label: user?.role.label ?? '',
                  tone: BadgeTone.info,
                  icon: Icons.verified_user_outlined,
                ),
              ],
            ),
          ),
          Expanded(
            child: EmptyState(
              icon: Icons.construction_outlined,
              title: '$title is coming soon',
              message: 'Signed in as ${user?.email ?? ''}.',
            ),
          ),
        ],
      ),
    );
  }
}
