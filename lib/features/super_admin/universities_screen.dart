import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/university.dart';
import '../../data/repositories/university_repository.dart';
import '../auth/auth_controller.dart';

const _newUniversityPath = '/super-admin/universities/new';

class UniversitiesScreen extends ConsumerStatefulWidget {
  const UniversitiesScreen({super.key});

  @override
  ConsumerState<UniversitiesScreen> createState() => _UniversitiesScreenState();
}

class _UniversitiesScreenState extends ConsumerState<UniversitiesScreen> {
  late final Stream<List<University>> _stream = ref
      .read(universityRepositoryProvider)
      .watchAll();

  Future<void> _toggle(University u, bool value) async {
    if (!value) {
      final ok = await showConfirmDialog(
        context,
        title: 'Deactivate ${u.name}?',
        message: 'New students will not be able to choose it. Existing accounts are not deleted.',
        confirmLabel: 'Deactivate',
        destructive: true,
      );
      if (!ok) return;
    }
    try {
      await ref.read(universityRepositoryProvider).setActive(u.id, value);
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _signOut() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Sign out of CampusMate?',
      message: 'You can sign back in at any time.',
      confirmLabel: 'Sign out',
    );
    if (ok) await ref.read(authControllerProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Universities'),
        actions: [
          // Platform Stats button (Added)
          IconButton(
            tooltip: 'Platform stats',
            icon: const Icon(Icons.insights_outlined),
            onPressed: () => context.push('/super-admin/stats'),
          ),
          IconButton(
            tooltip: 'Invite admins and teachers',
            icon: const Icon(Icons.person_add_alt_1_outlined),
            onPressed: () => context.push('/super-admin/invites'),
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: _signOut,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(_newUniversityPath),
        icon: const Icon(Icons.add),
        label: const Text('Add university'),
      ),
      body: StreamBuilder<List<University>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return const EmptyState(
              icon: Icons.cloud_off_outlined,
              title: "Couldn't load universities",
              message: 'Check your connection, and that your account has the superAdmin role and firestore.rules are published.',
            );
          }
          if (!snap.hasData) return const LoadingIndicator();

          final list = snap.data!;
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.account_balance_outlined,
              title: 'No universities yet',
              message:
                  'Add the first university so students can sign up under it.',
              actionLabel: 'Add university',
              onAction: () => context.push(_newUniversityPath),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              96,
            ),
            itemCount: list.length,
            separatorBuilder: (context, index) =>
                const SizedBox(height: AppSpacing.md - 4),
            itemBuilder: (context, index) {
              final u = list[index];
              return Reveal(
                key: ValueKey(u.id),
                delay: Duration(milliseconds: (index < 8 ? index : 8) * 60),
                child: _UniversityCard(
                  university: u,
                  onToggle: (v) => _toggle(u, v),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _UniversityCard extends StatelessWidget {
  const _UniversityCard({required this.university, required this.onToggle});

  final University university;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final u = university;

    return AppCard(
      child: Row(
        children: [
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              Icons.account_balance_outlined,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(u.name, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(u.emailHint, style: theme.textTheme.bodySmall),
                const SizedBox(height: AppSpacing.sm),
                StatusBadge(
                  label: u.isActive ? 'Active' : 'Inactive',
                  tone: u.isActive ? BadgeTone.success : BadgeTone.neutral,
                  icon: u.isActive
                      ? Icons.check_circle_outline
                      : Icons.pause_circle_outline,
                ),
              ],
            ),
          ),
          Switch(value: u.isActive, onChanged: onToggle),
        ],
      ),
    );
  }
}
