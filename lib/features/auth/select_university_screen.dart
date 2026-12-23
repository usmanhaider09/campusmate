import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/university.dart';
import 'auth_controller.dart';
import 'university_picker.dart';

/// Shown to a signed-in student who has not chosen a university yet.
class SelectUniversityScreen extends ConsumerStatefulWidget {
  const SelectUniversityScreen({super.key});

  @override
  ConsumerState<SelectUniversityScreen> createState() =>
      _SelectUniversityScreenState();
}

class _SelectUniversityScreenState
    extends ConsumerState<SelectUniversityScreen> {
  final _formKey = GlobalKey<FormState>();
  University? _university;
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    final university = _university;
    if (!_formKey.currentState!.validate() || university == null) return;

    setState(() {
      _loading = true;
      _error = null;
    });
    final error = await ref
        .read(authControllerProvider.notifier)
        .chooseUniversity(university);
    if (!mounted) return;
    // On success the router moves to the student home automatically.
    setState(() {
      _loading = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Choose your university.',
      subtitle: 'Your courses and deadlines are organised by university.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) ...[
              ErrorBanner(message: _error!),
              const SizedBox(height: AppSpacing.md),
            ],
            ...staggered([
              UniversityPicker(onChanged: (u) => _university = u),
              AppButton(
                label: 'Continue',
                isLoading: _loading,
                onPressed: _submit,
              ),
              AppButton(
                label: 'Sign out',
                variant: AppButtonVariant.text,
                onPressed: () =>
                    ref.read(authControllerProvider.notifier).signOut(),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
