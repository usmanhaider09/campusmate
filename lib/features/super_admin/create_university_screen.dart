import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/widgets.dart';
import '../../data/repositories/university_repository.dart';

class CreateUniversityScreen extends ConsumerStatefulWidget {
  const CreateUniversityScreen({super.key});

  @override
  ConsumerState<CreateUniversityScreen> createState() =>
      _CreateUniversityScreenState();
}

class _CreateUniversityScreenState
    extends ConsumerState<CreateUniversityScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _domain = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _domain.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(universityRepositoryProvider).create(
            name: _name.text,
            emailDomain: _domain.text,
          );
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('University added')),
      );
      router.pop();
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
    return Scaffold(
      appBar: AppBar(title: const Text('Add university')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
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
                        AppTextField(
                          label: 'University name',
                          hint: 'e.g. Northbridge University',
                          controller: _name,
                          prefixIcon: Icons.account_balance_outlined,
                          textInputAction: TextInputAction.next,
                          validator: (v) => Validators.required(
                              v, 'Enter the university name.'),
                        ),
                        AppTextField(
                          label: 'Email domain',
                          hint: 'northbridge.edu',
                          helper:
                              'Student and staff emails end with @ this domain.',
                          controller: _domain,
                          prefixIcon: Icons.alternate_email,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.done,
                          validator: Validators.domain,
                        ),
                        AppButton(
                          label: 'Save university',
                          isLoading: _loading,
                          onPressed: _submit,
                        ),
                      ],
                      startMs: 50,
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