import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/student_id.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/university.dart';
import '../shared/department_field.dart';
import 'auth_controller.dart';
import 'university_picker.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _department = TextEditingController();
  final _studentId = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  University? _university;
  bool _accepted = false;
  bool _termsError = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _department.dispose();
    _studentId.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final valid = _formKey.currentState!.validate();
    setState(() => _termsError = !_accepted);
    if (!valid || !_accepted) return;

    final university = _university;
    if (university == null) {
      setState(
        () => _error = 'No university selected. Pick your university from the list, or ask your university admin to add it first.',
      );
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    final error = await ref
        .read(authControllerProvider.notifier)
        .signUp(
          name: _name.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
          university: university,
          department: _department.text.trim(),
          studentId: StudentId.normalize(_studentId.text),
        );
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final university = _university;

    return AuthScaffold(
      title: 'Your semester starts here.',
      subtitle: 'Built for students. Shaped around you.',
      onBack: () => context.go('/login'),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              alignment: Alignment.topCenter,
              child: _error == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: ErrorBanner(message: _error!),
                    ),
            ),
            ...staggered([
              AppTextField(
                label: 'Full name',
                hint: 'Your full name',
                controller: _name,
                prefixIcon: Icons.person_outline,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                validator: (v) =>
                    Validators.required(v, 'Enter your full name.'),
              ),
              UniversityPicker(
                onChanged: (u) => setState(() {
                  _university = u;
                  _department.clear();
                }),
              ),
              if (university != null)
                DepartmentField(
                  key: ValueKey(university.id),
                  departments: university.departments,
                  controller: _department,
                ),
              AppTextField(
                label: 'Student ID',
                hint: 'e.g. 24ABBCS0036',
                helper: 'Your registration number from the university.',
                controller: _studentId,
                prefixIcon: Icons.badge_outlined,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
                maxLength: 30,
                validator: Validators.studentId,
              ),
              AppTextField(
                label: 'University email',
                hint: 'you@university.edu',
                controller: _email,
                prefixIcon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                validator: Validators.email,
              ),
              AppTextField(
                label: 'Password',
                hint: 'Create a secure password',
                helper: 'Use at least 8 characters, a number and a symbol.',
                controller: _password,
                isPassword: true,
                validator: Validators.newPassword,
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _accepted,
                    onChanged: (v) => setState(() {
                      _accepted = v ?? false;
                      if (_accepted) _termsError = false;
                    }),
                    title: Text(
                      'I agree to the Terms of Service and Privacy Policy. My academic data stays private.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  if (_termsError)
                    Text(
                      'Accept the terms before creating your account.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                ],
              ),
              AppButton(
                label: 'Create account',
                isLoading: _loading,
                onPressed: _submit,
              ),
              Center(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Already have an account?',
                      style: theme.textTheme.bodyMedium,
                    ),
                    TextButton(
                      onPressed: () => context.go('/login'),
                      child: const Text('Sign in'),
                    ),
                  ],
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
