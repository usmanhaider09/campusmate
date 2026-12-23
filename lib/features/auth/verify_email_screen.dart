import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/auth_repository.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import 'auth_controller.dart';

class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen>
    with WidgetsBindingObserver {
  static const _cooldownSeconds = 60;

  Timer? _timer;
  int _remaining = _cooldownSeconds;
  bool _checking = false;
  bool _resending = false;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    if (ref.read(authRepositoryProvider).verificationEmailFailed) {
      _remaining = 0;
      _error = 'We could not send the email. Tap Resend.';
    } else {
      _startCooldown();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  /// When the user comes back from their email app, check automatically.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _check(silent: true);
    }
  }

  void _startCooldown() {
    _timer?.cancel();
    _remaining = _cooldownSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _remaining--;
        if (_remaining <= 0) {
          _remaining = 0;
          t.cancel();
        }
      });
    });
  }

  Future<void> _check({bool silent = false}) async {
    if (_checking) return;

    setState(() {
      _checking = true;
      if (!silent) {
        _error = null;
        _info = null;
      }
    });

    final error = await ref
        .read(authControllerProvider.notifier)
        .checkEmailVerified();

    if (!mounted) return; // verified: the router already moved on

    setState(() {
      _checking = false;
      if (!silent) _error = error;
    });
  }

  Future<void> _resend() async {
    if (_remaining > 0 || _resending) return;

    setState(() {
      _resending = true;
      _error = null;
      _info = null;
    });

    final error = await ref
        .read(authControllerProvider.notifier)
        .resendVerification();

    if (!mounted) return;

    setState(() {
      _resending = false;
      _error = error;
      if (error == null) {
        _info = 'Verification email sent. Check your inbox and spam folder.';
        _startCooldown();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final email = ref.watch(authControllerProvider).user?.email ?? '';

    return AuthScaffold(
      title: 'Verify your email.',
      subtitle:
          'We sent a link to your email. Open it to activate your account.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            alignment: Alignment.topCenter,
            child: Column(
              children: [
                if (_error != null) ...[
                  ErrorBanner(message: _error!),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (_info != null) ...[
                  _InfoBanner(message: _info!),
                  const SizedBox(height: AppSpacing.md),
                ],
              ],
            ),
          ),
          ...staggered([
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: [
                  Container(
                    height: 64,
                    width: 64,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.mark_email_unread_outlined,
                      size: 30,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text('Check your inbox', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'A verification link was sent to',
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    email,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.primary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    "Can't find it? Check your spam folder. Only use the most recent link.",
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            AppButton(
              label: "I've verified my email",
              icon: Icons.verified_outlined,
              isLoading: _checking,
              onPressed: () => _check(),
            ),
            AppButton(
              label: _remaining > 0
                  ? 'Resend email in ${_remaining}s'
                  : 'Resend email',
              icon: Icons.refresh,
              variant: AppButtonVariant.secondary,
              isLoading: _resending,
              onPressed: _remaining > 0 ? null : _resend,
            ),
            AppButton(
              label: 'Use a different account',
              variant: AppButtonVariant.text,
              onPressed: () =>
                  ref.read(authControllerProvider.notifier).signOut(),
            ),
          ]),
        ],
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md - 4),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check_circle_outline, color: scheme.primary, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
