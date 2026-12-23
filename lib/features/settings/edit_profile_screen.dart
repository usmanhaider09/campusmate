import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/student_id.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/widgets.dart';
import '../auth/auth_controller.dart';
import '../shared/department_field.dart';
import '../shared/live_university_provider.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  static const _ordinals = [
    '1st',
    '2nd',
    '3rd',
    '4th',
    '5th',
    '6th',
    '7th',
    '8th',
    '9th',
    '10th',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _department;
  late final TextEditingController _batch;
  late final TextEditingController _studentId;

  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authControllerProvider).user;
    _name = TextEditingController(text: user?.name ?? '');
    _department = TextEditingController(text: user?.department ?? '');
    _batch = TextEditingController(text: user?.batch ?? '');
    _studentId = TextEditingController(text: user?.studentId ?? '');
    for (final c in [_name, _department, _batch, _studentId]) {
      c.addListener(_rebuild);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _department.dispose();
    _batch.dispose();
    _studentId.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  bool get _isDirty {
    final user = ref.read(authControllerProvider).user;
    if (user == null) return false;
    return _name.text.trim() != user.name ||
        _department.text.trim() != user.department ||
        _batch.text.trim() != user.batch ||
        StudentId.normalize(_studentId.text) != user.studentId;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });

    // Save the official department name, so "CS" and "Computer Science"
    // are never counted as two departments.
    final university = ref.read(liveUniversityProvider).value;
    final typed = _department.text.trim();
    final department = university?.resolveDepartment(typed) ?? typed;

    final error = await ref
        .read(authControllerProvider.notifier)
        .updateProfile(
          name: _name.text.trim(),
          department: department,
          batch: _batch.text.trim(),
          studentId: StudentId.normalize(_studentId.text),
        );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _loading = false;
        _error = error;
      });
      return;
    }
    messenger.showSnackBar(const SnackBar(content: Text('Profile saved')));
    router.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = ref.watch(authControllerProvider).user;
    final university = ref.watch(liveUniversityProvider).value;

    return PopScope(
      canPop: !_isDirty,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final discard = await showConfirmDialog(
          context,
          title: 'Discard your changes?',
          message: 'Your edits to your profile will not be saved.',
          confirmLabel: 'Discard',
          cancelLabel: 'Keep editing',
          destructive: true,
        );
        if (discard && context.mounted) context.pop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Edit profile')),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.md - 4,
            ),
            child: AppButton(
              label: 'Save profile',
              isLoading: _loading,
              onPressed: _save,
            ),
          ),
        ),
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null) ...[
                      ErrorBanner(message: _error!),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    ...staggered(
                      [
                        FormSection(
                          title: 'About you',
                          children: [
                            AppTextField(
                              label: 'Full name',
                              hint: 'Your full name',
                              controller: _name,
                              prefixIcon: Icons.person_outline,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              maxLength: 80,
                              validator: (v) => Validators.required(
                                v,
                                'Enter your full name.',
                              ),
                            ),
                            DepartmentField(
                              key: ValueKey(university?.id ?? 'none'),
                              departments: university?.departments ?? const [],
                              controller: _department,
                            ),
                            AppTextField(
                              label: 'Batch (optional)',
                              hint: 'e.g. 1st batch, or Batch 2024',
                              helper: 'Pick a quick option below, or type your own.',
                              controller: _batch,
                              prefixIcon: Icons.groups_outlined,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              maxLength: 30,
                            ),
                            ChoiceChipRow<String>(
                              selected: _batch.text.trim(),
                              onSelected: (v) => _batch.text = v,
                              options: [
                                for (final n in _ordinals)
                                  ChoiceOption('$n batch', '$n batch'),
                              ],
                            ),
                            AppTextField(
                              label: 'Student ID',
                              hint: 'e.g. 24ABBCS0036',
                              helper: 'Your registration number from the university.',
                              controller: _studentId,
                              prefixIcon: Icons.badge_outlined,
                              textCapitalization: TextCapitalization.characters,
                              textInputAction: TextInputAction.done,
                              maxLength: 30,
                              validator: Validators.studentId,
                            ),
                          ],
                        ),
                        FormSection(
                          title: 'Account',
                          subtitle: 'These cannot be changed here.',
                          children: [
                            _Locked(
                              icon: Icons.mail_outline,
                              label: 'Email',
                              value: user?.email ?? '',
                            ),
                            _Locked(
                              icon: Icons.account_balance_outlined,
                              label: 'University',
                              value: university?.name ?? 'Not available',
                            ),
                            Text(
                              'To change your email or university, contact your university admin.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ],
                      startMs: 50,
                      gap: AppSpacing.md,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Locked extends StatelessWidget {
  const _Locked({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
            Icon(
              Icons.lock_outline,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ],
    );
  }
}
