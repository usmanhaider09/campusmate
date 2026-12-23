import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/invite.dart';
import '../../data/models/university.dart';
import '../../data/repositories/invite_repository.dart';
import '../../data/repositories/university_repository.dart';
import '../../services/firebase_providers.dart';

class _People {
  const _People(this.students, this.teachers, this.admins);

  final int? students;
  final int? teachers;
  final int? admins;

  bool get hasGaps => students == null || teachers == null || admins == null;
}

final _universitiesStatsProvider = StreamProvider.autoDispose<List<University>>(
  (ref) => ref.watch(universityRepositoryProvider).watchAll(),
);

final _invitesStatsProvider = StreamProvider.autoDispose<List<Invite>>(
  (ref) => ref.watch(inviteRepositoryProvider).watchAll(),
);

/// Counts people by role. A count that the database refuses shows as "—".
final _peopleProvider = FutureProvider.autoDispose<_People>((ref) async {
  final users = ref.watch(firestoreProvider).collection('users');

  Future<int?> count(String role) async {
    try {
      final snap = await users.where('role', isEqualTo: role).count().get();
      return snap.count;
    } catch (_) {
      return null;
    }
  }

  final r = await Future.wait<int?>([
    count('student'),
    count('teacher'),
    count('admin'),
  ]);
  return _People(r[0], r[1], r[2]);
});

/// A quick look at the whole platform, for the Super Admin.
class PlatformStatsScreen extends ConsumerWidget {
  const PlatformStatsScreen({super.key});

  String _show(int? v) => v == null ? '—' : '$v';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final unis = ref.watch(_universitiesStatsProvider);
    final invites = ref.watch(_invitesStatsProvider);
    final people = ref.watch(_peopleProvider);

    if (unis.hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Platform stats')),
        body: const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load stats",
          message: 'Check your connection, and that your account has the superAdmin role and firestore.rules are published.',
        ),
      );
    }

    final uniList = unis.value;
    final inviteList = invites.value;
    final peopleValue = people.value;

    String uniCount(bool Function(University u) test) =>
        uniList == null ? '…' : '${uniList.where(test).length}';
    String inviteCount(InviteStatus s) => inviteList == null
        ? '…'
        : '${inviteList.where((i) => i.status == s).length}';
    String peopleCount(int? Function(_People p) pick) =>
        peopleValue == null ? '…' : _show(pick(peopleValue));

    return Scaffold(
      appBar: AppBar(title: const Text('Platform stats')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(_peopleProvider);
          await ref.read(_peopleProvider.future);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          children: [
            Text('Universities', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            _tiles([
              _StatTile(
                icon: Icons.account_balance_outlined,
                tint: AppTints.sky,
                label: 'Total',
                value: uniCount((u) => true),
              ),
              _StatTile(
                icon: Icons.check_circle_outline,
                tint: AppTints.mint,
                label: 'Active',
                value: uniCount((u) => u.isActive),
              ),
              _StatTile(
                icon: Icons.pause_circle_outline,
                tint: AppTints.butter,
                label: 'Inactive',
                value: uniCount((u) => !u.isActive),
              ),
            ]),
            const SizedBox(height: AppSpacing.lg),
            Text('People', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            _tiles([
              _StatTile(
                icon: Icons.school_outlined,
                tint: AppTints.lavender,
                label: 'Students',
                value: peopleCount((p) => p.students),
              ),
              _StatTile(
                icon: Icons.co_present_outlined,
                tint: AppTints.sky,
                label: 'Teachers',
                value: peopleCount((p) => p.teachers),
              ),
              _StatTile(
                icon: Icons.admin_panel_settings_outlined,
                tint: AppTints.mint,
                label: 'Uni admins',
                value: peopleCount((p) => p.admins),
              ),
            ]),
            if (peopleValue != null && peopleValue.hasGaps) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Some counts are unavailable. Your Firestore rules may not let the Super Admin count users.',
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Text('Invites', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            _tiles([
              _StatTile(
                icon: Icons.schedule,
                tint: AppTints.butter,
                label: 'Pending',
                value: inviteCount(InviteStatus.pending),
              ),
              _StatTile(
                icon: Icons.verified_outlined,
                tint: AppTints.mint,
                label: 'Accepted',
                value: inviteCount(InviteStatus.claimed),
              ),
              _StatTile(
                icon: Icons.block_outlined,
                tint: AppTints.rose,
                label: 'Revoked',
                value: inviteCount(InviteStatus.revoked),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _tiles(List<Widget> tiles) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.md - 4),
          Expanded(child: tiles[i]),
        ],
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.tint,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final AppTint tint;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 36,
            width: 36,
            decoration: BoxDecoration(
              color: tint.background(context),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(icon, size: 20, color: tint.ink(context)),
          ),
          const SizedBox(height: AppSpacing.md - 4),
          Text(value, style: theme.textTheme.headlineSmall),
          Text(
            label,
            style: theme.textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
