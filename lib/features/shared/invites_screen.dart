import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/user_role.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/invite.dart';
import '../../data/models/university.dart';
import '../../data/repositories/invite_repository.dart';
import '../../data/repositories/university_repository.dart';
import '../auth/auth_controller.dart';

final _invitesProvider = StreamProvider.autoDispose<List<Invite>>((ref) {
  final user = ref.watch(authControllerProvider).user;

  if (user == null) return Stream.value(const <Invite>[]);

  final repo = ref.watch(inviteRepositoryProvider);

  if (user.role == UserRole.superAdmin) return repo.watchAll();

  final uni = user.universityId;

  if (user.role == UserRole.admin && uni != null) {
    return repo.watchForUniversity(uni);
  }

  return Stream.value(const <Invite>[]);
});

final _universitiesProvider = StreamProvider.autoDispose<List<University>>(
  (ref) => ref.watch(universityRepositoryProvider).watchAll(),
);

/// Invite teachers (University Admin) or admins and teachers (Super Admin).
class InvitesScreen extends ConsumerWidget {
  const InvitesScreen({super.key});

  Future<void> _openSheet(BuildContext context, List<University> unis) async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _InviteSheet(universities: unis),
    );

    if (created == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Invite created. Ask them to sign up with that exact email.',
          ),
        ),
      );
    }
  }

  Future<void> _revoke(
    BuildContext context,
    WidgetRef ref,
    Invite invite,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Revoke this invite?',
      message:
          '${invite.email} will not get the ${invite.role.label} role when they sign up.',
      confirmLabel: 'Revoke',
      destructive: true,
    );

    if (!ok || !context.mounted) return;

    try {
      await ref.read(inviteRepositoryProvider).revoke(invite.email);
    } on AppException catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  // NEW: Change the role of an already claimed invite.
  Future<void> _changeRole(
    BuildContext context,
    WidgetRef ref,
    Invite invite,
  ) async {
    final newRole = invite.role == UserRole.admin
        ? UserRole.teacher
        : UserRole.admin;

    final ok = await showConfirmDialog(
      context,
      title: 'Change role?',
      message: '${invite.email} will become ${newRole.label}.',
      confirmLabel: 'Change',
    );

    if (!ok || !context.mounted) return;

    try {
      await ref
          .read(inviteRepositoryProvider)
          .changeRole(invite.email, newRole);
    } on AppException catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;
    final isSuper = user?.role == UserRole.superAdmin;

    final invites = ref.watch(_invitesProvider);
    final unis = ref.watch(_universitiesProvider).value ?? const <University>[];

    final names = {for (final u in unis) u.id: u.name};

    return Scaffold(
      appBar: AppBar(
        title: Text(isSuper ? 'Invite admins and teachers' : 'Invite teachers'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openSheet(context, unis),
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: const Text('Invite'),
      ),
      body: invites.when(
        loading: () => const LoadingIndicator(),
        error: (error, stack) => const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load invites",
          message: 'Check your connection, and that the latest firestore.rules are published.',
        ),
        data: (list) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              96,
            ),
            children: [
              const _HowItWorks(),
              const SizedBox(height: AppSpacing.md),
              if (list.isEmpty)
                const EmptyState(
                  icon: Icons.mail_outline,
                  title: 'No invites yet',
                  message: 'Tap Invite to give someone a role.',
                )
              else
                for (var i = 0; i < list.length; i++) ...[
                  Reveal(
                    key: ValueKey(list[i].email),
                    delay: Duration(milliseconds: (i < 8 ? i : 8) * 50),
                    child: _InviteCard(
                      invite: list[i],
                      universityName: isSuper
                          ? names[list[i].universityId]
                          : null,
                      onRevoke: () => _revoke(context, ref, list[i]),

                      // NEW: Only Super Admin can change roles.
                      onChangeRole: isSuper
                          ? () => _changeRole(context, ref, list[i])
                          : null,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md - 4),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.md - 4),
          Expanded(
            child: Text(
              'CampusMate does not send an email for you. Tell the person to '
              'sign up (or log in) with exactly this email and verify it. '
              'Their role is applied automatically.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard({
    required this.invite,
    required this.onRevoke,
    this.universityName,
    this.onChangeRole, // NEW
  });

  final Invite invite;
  final String? universityName;
  final VoidCallback onRevoke;
  final VoidCallback? onChangeRole; // NEW

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final (label, tone, icon) = switch (invite.status) {
      InviteStatus.pending => (
        'Waiting',
        BadgeTone.warning,
        Icons.hourglass_top_outlined,
      ),
      InviteStatus.claimed => (
        'Accepted',
        BadgeTone.success,
        Icons.check_circle_outline,
      ),
      InviteStatus.revoked => (
        'Revoked',
        BadgeTone.neutral,
        Icons.block_outlined,
      ),
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(invite.email, style: theme.textTheme.titleMedium),
          if (universityName != null) ...[
            const SizedBox(height: 2),
            Text(universityName!, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              StatusBadge(
                label: invite.role.label,
                tone: BadgeTone.info,
                icon: Icons.badge_outlined,
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusBadge(label: label, tone: tone, icon: icon),
              const Spacer(),
              if (invite.status == InviteStatus.pending)
                TextButton(onPressed: onRevoke, child: const Text('Revoke')),
            ],
          ),

          // NEW: Change role button for accepted invites.
          if (invite.status == InviteStatus.claimed && onChangeRole != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onChangeRole,
                child: Text(
                  invite.role == UserRole.admin
                      ? 'Make Teacher'
                      : 'Make University Admin',
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _InviteSheet extends ConsumerStatefulWidget {
  const _InviteSheet({required this.universities});

  final List<University> universities;

  @override
  ConsumerState<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<_InviteSheet> {
  final _email = TextEditingController();

  UserRole _role = UserRole.teacher;
  String? _universityId;

  bool _loading = false;
  String? _error;

  bool get _isSuper =>
      ref.read(authControllerProvider).user?.role == UserRole.superAdmin;

  @override
  void initState() {
    super.initState();

    if (_isSuper) _role = UserRole.admin;
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final me = ref.read(authControllerProvider).user;
    if (me == null) return;

    final email = _email.text.trim().toLowerCase();

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }

    final uni = _isSuper ? _universityId : me.universityId;

    if (uni == null) {
      setState(() => _error = 'Choose a university.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ref
          .read(inviteRepositoryProvider)
          .create(
            email: email,
            role: _isSuper ? _role : UserRole.teacher,
            universityId: uni,
            invitedBy: me.uid,
          );

      if (mounted) Navigator.of(context).pop(true);
    } on AppException catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final active = widget.universities.where((u) => u.isActive).toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _isSuper ? 'Invite someone' : 'Invite a teacher',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            if (_error != null) ...[
              ErrorBanner(message: _error!),
              const SizedBox(height: AppSpacing.md),
            ],
            AppTextField(
              label: 'Email address',
              hint: 'name@university.edu',
              controller: _email,
              prefixIcon: Icons.mail_outline,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
            ),
            if (_isSuper) ...[
              const SizedBox(height: AppSpacing.md),
              Text('Role', style: theme.textTheme.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('University admin'),
                    selected: _role == UserRole.admin,
                    onSelected: (_) => setState(() => _role = UserRole.admin),
                  ),
                  ChoiceChip(
                    label: const Text('Teacher'),
                    selected: _role == UserRole.teacher,
                    onSelected: (_) => setState(() => _role = UserRole.teacher),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text('University', style: theme.textTheme.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              if (active.isEmpty)
                Text(
                  'Add a university first.',
                  style: theme.textTheme.bodySmall,
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final u in active)
                      ChoiceChip(
                        label: Text(u.name),
                        selected: _universityId == u.id,
                        onSelected: (_) => setState(() => _universityId = u.id),
                      ),
                  ],
                ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: 'Create invite',
              isLoading: _loading,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
