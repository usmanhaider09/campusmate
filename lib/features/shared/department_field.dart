import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/university.dart';

/// A department field. When the university has a list of departments, the
/// user picks one from it, so "CS" and "Computer Science" can never become two
/// departments. Without a list it is a plain text field. Put it inside a Form.
class DepartmentField extends StatelessWidget {
  const DepartmentField({
    super.key,
    required this.departments,
    required this.controller,
    this.label = 'Department',
    this.required = true,
  });

  final List<Department> departments;
  final TextEditingController controller;
  final String label;
  final bool required;

  String get _label => required ? label : '$label (optional)';

  Future<String?> _pick(BuildContext context, String current) {
    final theme = Theme.of(context);
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetContext).size.height * 0.7,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Text(
                'Choose a department',
                style: theme.textTheme.titleLarge,
              ),
            ),
            if (!required)
              ListTile(
                leading: const Icon(Icons.block),
                title: const Text('No department'),
                onTap: () => Navigator.of(sheetContext).pop(''),
              ),
            for (final d in departments)
              ListTile(
                title: Text(d.name),
                trailing: d.name == current
                    ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(d.name),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                0,
              ),
              child: Text(
                "Can't find yours? Ask your university admin to add it.",
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (departments.isEmpty) {
      return AppTextField(
        label: _label,
        hint: 'e.g. Computer Science',
        controller: controller,
        prefixIcon: Icons.apartment_outlined,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        maxLength: 60,
        validator: required
            ? (v) => (v ?? '').trim().isEmpty ? 'Enter your department.' : null
            : null,
      );
    }

    return FormField<String>(
      initialValue: controller.text,
      validator: (v) => required && (v ?? '').trim().isEmpty
          ? 'Choose your department.'
          : null,
      builder: (state) {
        final theme = Theme.of(state.context);
        final scheme = theme.colorScheme;
        final value = (state.value ?? '').trim();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_label, style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm - 2),
            AppCard(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 14,
              ),
              onTap: () async {
                final picked = await _pick(state.context, value);
                if (picked == null) return;
                controller.text = picked;
                state.didChange(picked);
              },
              child: Row(
                children: [
                  Icon(
                    Icons.apartment_outlined,
                    color: value.isEmpty
                        ? scheme.onSurfaceVariant
                        : scheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      value.isEmpty ? 'Select a department' : value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: value.isEmpty
                          ? theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            )
                          : theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
            if (state.hasError)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text(
                  state.errorText!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.error,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
