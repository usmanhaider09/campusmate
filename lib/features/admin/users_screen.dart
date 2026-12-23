import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/user_role.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/university.dart';
import '../../data/models/user_profile.dart';
import '../../data/repositories/university_users_repository.dart';
import '../auth/auth_controller.dart';
import '../shared/live_university_provider.dart';
import 'admin_providers.dart';

enum _UserFilter { all, teachers, students }

const _allDepartments = '__all__';
const _departmentNotSet = '__none__';

/// The people of the admin's university: search them, filter them by role or
/// department, and suspend or re-activate students and teachers. Only profile
/// details are shown; a student's courses, attendance and grades stay private
/// to the student.
class UsersScreen extends ConsumerStatefulWidget {
  const UsersScreen({super.key});

  @override
  ConsumerState<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends ConsumerState<UsersScreen> {
  final _search = TextEditingController();
  _UserFilter _filter = _UserFilter.all;

  /// null = every department; [_departmentNotSet] = nobody's department set.
  String? _department;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _toggle(UserProfile user, bool active) async {
    if (!active) {
      final ok = await showConfirmDialog(
        context,
        title: 'Suspend ${user.name}?',
        message: 'They will not be able to log in until you activate them again. Nothing is deleted.',
        confirmLabel: 'Suspend',
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    try {
      await ref
          .read(universityUsersRepositoryProvider)
          .setActive(user.uid, active);
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authControllerProvider).user;
    final users = ref.watch(universityUsersProvider);
    final uni = ref.watch(liveUniversityProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Users')),
      body: users.when(
        loading: () => const LoadingIndicator(),
        error: (error, stack) => const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load users",
          message: 'Check your connection, and that the latest firestore.rules are published.',
        ),
        data: (all) => _body(context, all, me?.uid, uni),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    List<UserProfile> all,
    String? myUid,
    University? uni,
  ) {
    final theme = Theme.of(context);

    /// The official name of a person's department ("" if they have none).
    String departmentOf(UserProfile u) {
      final raw = u.department.trim();
      if (raw.isEmpty) return '';
      return uni?.resolveDepartment(raw) ?? raw;
    }

    final teachers = all.where((u) => u.role == UserRole.teacher).length;
    final students = all.where((u) => u.role == UserRole.student).length;
    final suspended = all.where((u) => !u.isActive).length;

    // Departments to choose from: the official list, plus any name that
    // people use which is not on it yet.
    final names = <String>{
      if (uni != null) ...uni.departments.map((d) => d.name),
      ...all.map(departmentOf).where((d) => d.isNotEmpty),
    }.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    int countIn(String name) => all
        .where(
          (u) =>
              normalizeDepartment(departmentOf(u)) == normalizeDepartment(name),
        )
        .length;
    final notSetCount = all.where((u) => departmentOf(u).isEmpty).length;

    final query = _search.text.trim().toLowerCase();
    final shown = all.where((u) {
      final byRole = switch (_filter) {
        _UserFilter.all => true,
        _UserFilter.teachers => u.role == UserRole.teacher,
        _UserFilter.students => u.role == UserRole.student,
      };
      if (!byRole) return false;

      final wanted = _department;
      if (wanted != null) {
        final d = departmentOf(u);
        if (wanted == _departmentNotSet) {
          if (d.isNotEmpty) return false;
        } else if (normalizeDepartment(d) != normalizeDepartment(wanted)) {
          return false;
        }
      }

      if (query.isEmpty) return true;
      return u.name.toLowerCase().contains(query) ||
          u.email.toLowerCase().contains(query) ||
          u.studentId.toLowerCase().contains(query);
    }).toList();

    final departmentLabel = _department == null
        ? 'All departments'
        : (_department == _departmentNotSet
              ? 'Department not set'
              : _department!);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md + 4,
        AppSpacing.md,
        AppSpacing.md + 4,
        AppSpacing.lg,
      ),
      children: [
        Reveal(
          child: HeroCard(
            tint: AppTints.sky,
            builder: (context, style) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'YOUR UNIVERSITY',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: style.muted,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: AppSpacing.md - 4),
                Row(
                  children: [
                    _Count(value: students, label: 'Students', style: style),
                    _Count(value: teachers, label: 'Teachers', style: style),
                    _Count(value: suspended, label: 'Suspended', style: style),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search by name, email or student ID',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(_search.clear),
                  ),
          ),
        ),
        const SizedBox(height: AppSpacing.md - 4),
        ChoiceChipRow<_UserFilter>(
          selected: _filter,
          onSelected: (value) => setState(() => _filter = value),
          options: [
            ChoiceOption(_UserFilter.all, 'All (${all.length})'),
            ChoiceOption(_UserFilter.teachers, 'Teachers ($teachers)'),
            ChoiceOption(_UserFilter.students, 'Students ($students)'),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: PopupMenuButton<String>(
            tooltip: 'Filter by department',
            onSelected: (value) => setState(
              () => _department = value == _allDepartments ? null : value,
            ),
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: _allDepartments,
                child: Text('All departments'),
              ),
              for (final n in names)
                PopupMenuItem(value: n, child: Text('$n (${countIn(n)})')),
              PopupMenuItem(
                value: _departmentNotSet,
                child: Text('Not set ($notSetCount)'),
              ),
            ],
            child: Chip(
              avatar: const Icon(Icons.apartment_outlined, size: 18),
              label: Text(departmentLabel),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (shown.isEmpty)
          EmptyState(
            icon: Icons.groups_outlined,
            title: all.isEmpty ? 'No users yet' : 'No matches',
            message: all.isEmpty
                ? 'Students appear here after they sign up and choose your university. Invite teachers from the Admin home.'
                : 'Try a different name or filter.',
          )
        else
          for (var i = 0; i < shown.length; i++) ...[
            Reveal(
              key: ValueKey(shown[i].uid),
              delay: Duration(milliseconds: (i < 8 ? i : 8) * 40),
              child: _UserCard(
                user: shown[i],
                department: departmentOf(shown[i]),
                canToggle:
                    shown[i].uid != myUid &&
                    (shown[i].role == UserRole.student ||
                        shown[i].role == UserRole.teacher),
                onToggle: (value) => _toggle(shown[i], value),
              ),
            ),
            const SizedBox(height: AppSpacing.md - 4),
          ],
      ],
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.value, required this.label, required this.style});

  final int value;
  final String label;
  final HeroStyle style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: theme.textTheme.headlineMedium?.copyWith(
              color: style.strong,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(color: style.muted),
          ),
        ],
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.user,
    required this.department,
    required this.canToggle,
    required this.onToggle,
  });

  final UserProfile user;

  /// The official name of the user's department ("" if none).
  final String department;
  final bool canToggle;
  final ValueChanged<bool> onToggle;

  AppTint get _tint => switch (user.role) {
    UserRole.teacher => AppTints.sky,
    UserRole.student => AppTints.lavender,
    _ => AppTints.butter,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = _tint;

    final detail = [
      user.studentId,
      department,
      user.batch,
    ].where((s) => s.trim().isNotEmpty).join(' · ');

    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 44,
            width: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tint.background(context),
              shape: BoxShape.circle,
            ),
            child: Text(
              user.name.trim().isEmpty
                  ? '?'
                  : user.name.trim()[0].toUpperCase(),
              style: theme.textTheme.titleMedium?.copyWith(
                color: tint.ink(context),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name.isEmpty ? 'Unnamed' : user.name,
                  style: theme.textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  user.email,
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusBadge(
                      label: user.role.label,
                      tone: BadgeTone.info,
                      icon: Icons.badge_outlined,
                    ),
                    if (!user.isActive)
                      const StatusBadge(
                        label: 'Suspended',
                        tone: BadgeTone.danger,
                        icon: Icons.block_outlined,
                      ),
                  ],
                ),
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    detail,
                    style: theme.textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (canToggle) ...[
            const SizedBox(width: AppSpacing.sm),
            Semantics(
              label: 'Account active for ${user.name}',
              child: Switch(value: user.isActive, onChanged: onToggle),
            ),
          ],
        ],
      ),
    );
  }
}
