import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/user_role.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/master_course.dart';
import '../../data/models/university.dart';
import '../../data/models/user_profile.dart';
import '../../data/repositories/university_repository.dart';
import '../shared/live_university_provider.dart';
import 'admin_providers.dart';

class _Unlisted {
  _Unlisted(this.label);

  final String label;
  int students = 0;
  int courses = 0;
}

/// The university admin's official list of departments.
class ManageDepartmentsScreen extends ConsumerWidget {
  const ManageDepartmentsScreen({super.key});

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    University uni,
    List<Department> list,
  ) async {
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    try {
      await ref
          .read(universityRepositoryProvider)
          .saveDepartments(uni.id, list);
    } on AppException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    University uni, {
    Department? existing,
    String? prefillName,
  }) async {
    final result = await showDialog<Department>(
      context: context,
      builder: (_) => _DepartmentDialog(
        existing: existing,
        prefillName: prefillName,
        others: [
          for (final d in uni.departments)
            if (d.name != existing?.name) d,
        ],
      ),
    );
    if (result == null || !context.mounted) return;

    final list = [...uni.departments];
    final i = existing == null
        ? -1
        : list.indexWhere((d) => d.name == existing.name);
    if (i >= 0) {
      list[i] = result;
    } else {
      list.add(result);
    }
    await _save(context, ref, uni, list);
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    University uni,
    Department d,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Remove ${d.name}?',
      message: 'Students and courses keep the name they have. It will show under "Not in your list yet" until you add it again.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await _save(context, ref, uni, [
      for (final x in uni.departments)
        if (x.name != d.name) x,
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final uniAsync = ref.watch(liveUniversityProvider);
    final uni = uniAsync.value;
    final people = ref.watch(universityUsersProvider).value;
    final courses = ref.watch(masterCoursesProvider).value;

    if (uniAsync.hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Manage departments')),
        body: const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load your university",
          message: 'Check your connection and try again.',
        ),
      );
    }
    if (uni == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Manage departments')),
        body: const LoadingIndicator(),
      );
    }

    final students = (people ?? const <UserProfile>[])
        .where((u) => u.role == UserRole.student)
        .toList();

    final studentCount = <String, int>{};
    final unlisted = <String, _Unlisted>{};

    for (final s in students) {
      final raw = s.department.trim();
      if (raw.isEmpty) continue;
      final official = uni.resolveDepartment(raw);
      if (official != null) {
        studentCount[official] = (studentCount[official] ?? 0) + 1;
      } else {
        unlisted
            .putIfAbsent(normalizeDepartment(raw), () => _Unlisted(raw))
            .students++;
      }
    }
    for (final c in courses ?? const <MasterCourse>[]) {
      final raw = c.department.trim();
      if (raw.isEmpty) continue;
      if (uni.resolveDepartment(raw) == null) {
        unlisted
            .putIfAbsent(normalizeDepartment(raw), () => _Unlisted(raw))
            .courses++;
      }
    }
    final unlistedList = unlisted.values.toList()
      ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));

    return Scaffold(
      appBar: AppBar(title: const Text('Manage departments')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref, uni),
        icon: const Icon(Icons.add),
        label: const Text('Add department'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          96,
        ),
        children: [
          AppCard(
            child: Text(
              'Students choose their department from this list when they sign up. Add other names people use (like CS for Computer Science) so they are counted together. Names made of the first letters, like CS or EE, are recognised automatically.',
              style: theme.textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (uni.departments.isEmpty)
            const EmptyState(
              icon: Icons.apartment_outlined,
              title: 'No departments yet',
              message: 'Add your departments so students can pick theirs. Until then they type it in themselves.',
            )
          else
            for (final d in uni.departments) ...[
              AppCard(
                onTap: () => _edit(context, ref, uni, existing: d),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.name, style: theme.textTheme.titleMedium),
                          Text(
                            '${studentCount[d.name] ?? 0} students',
                            style: theme.textTheme.bodySmall,
                          ),
                          if (d.aliases.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final a in d.aliases)
                                  StatusBadge(label: a),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove ${d.name}',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(context, ref, uni, d),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md - 4),
            ],
          if (unlistedList.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            const SectionHeader(title: 'Not in your list yet'),
            for (final u in unlistedList) ...[
              AppCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(u.label, style: theme.textTheme.titleSmall),
                          Text(
                            '${u.students} students · ${u.courses} courses',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    AppButton(
                      label: 'Add',
                      icon: Icons.add,
                      expand: false,
                      variant: AppButtonVariant.secondary,
                      onPressed: () =>
                          _edit(context, ref, uni, prefillName: u.label),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md - 4),
            ],
          ],
        ],
      ),
    );
  }
}

class _DepartmentDialog extends StatefulWidget {
  const _DepartmentDialog({
    required this.others,
    this.existing,
    this.prefillName,
  });

  final Department? existing;
  final String? prefillName;

  /// The other departments, to stop two with the same name.
  final List<Department> others;

  @override
  State<_DepartmentDialog> createState() => _DepartmentDialogState();
}

class _DepartmentDialogState extends State<_DepartmentDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.name ?? widget.prefillName ?? '',
  );
  late final TextEditingController _aliases = TextEditingController(
    text: widget.existing?.aliases.join(', ') ?? '',
  );

  @override
  void dispose() {
    _name.dispose();
    _aliases.dispose();
    super.dispose();
  }

  String? _validateName(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Enter the department name.';
    final key = normalizeDepartment(t);
    for (final d in widget.others) {
      if (normalizeDepartment(d.name) == key) {
        return 'This department already exists.';
      }
    }
    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final name = _name.text.trim();

    final seen = <String>{normalizeDepartment(name)};
    final aliases = <String>[];
    void add(String raw) {
      final t = raw.trim();
      if (t.isEmpty) return;
      if (seen.add(normalizeDepartment(t))) aliases.add(t);
    }

    for (final a in _aliases.text.split(',')) {
      add(a);
    }
    // After a rename, the old name keeps working as another name.
    final old = widget.existing?.name;
    if (old != null) add(old);

    Navigator.of(context).pop(Department(name: name, aliases: aliases));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null ? 'Add department' : 'Edit department',
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                label: 'Department name',
                hint: 'e.g. Computer Science',
                controller: _name,
                textCapitalization: TextCapitalization.words,
                maxLength: 60,
                validator: _validateName,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                label: 'Other names (optional)',
                hint: 'e.g. CS, CSE',
                helper: 'Separate with commas. Anyone who writes one of these is counted in this department.',
                controller: _aliases,
                maxLength: 120,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}
