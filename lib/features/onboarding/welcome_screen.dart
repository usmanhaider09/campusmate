import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.primaryDeep,
      body: Stack(
        children: [
          Positioned(
            top: -90,
            right: -70,
            child: _Circle(260, 0.08, AppColors.accent),
          ),
          Positioned(
            bottom: 140,
            left: -90,
            child: _Circle(220, 0.05, Colors.white),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: AppSpacing.md),
                      const Reveal(
                        scaleFrom: 0.7,
                        slide: Offset.zero,
                        child: BrandLogo(size: 60, light: true),
                      ),
                      const Spacer(),
                      Reveal(
                        delay: const Duration(milliseconds: 150),
                        child: Text(
                          'Ready when\nyou are.',
                          style: theme.textTheme.displaySmall?.copyWith(
                            color: AppColors.onDeep,
                            fontSize: 40,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Reveal(
                        delay: const Duration(milliseconds: 250),
                        child: Text(
                          'Create your ${AppConfig.appName} account in a minute, or log in to pick up where you left off.',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: AppColors.onDeepMuted,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Reveal(
                        delay: const Duration(milliseconds: 350),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () => context.go('/signup'),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.onDeep,
                              foregroundColor: AppColors.primaryDeep,
                            ),
                            child: const Text('Create account'),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md - 4),
                      Reveal(
                        delay: const Duration(milliseconds: 420),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: () => context.go('/login'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.onDeep,
                              side: const BorderSide(color: Colors.white38),
                            ),
                            child: const Text('I already have an account'),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Center(
                        child: Text(
                          'Your academic data stays private.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.onDeepMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle(this.size, this.opacity, this.color);

  final double size;
  final double opacity;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: opacity),
      ),
    );
  }
}
