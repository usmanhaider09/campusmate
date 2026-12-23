import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import 'auth_controller.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(authControllerProvider.notifier).initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: AppColors.primaryDeep,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Reveal(
              scaleFrom: 0.5,
              slide: Offset.zero,
              duration: Duration(milliseconds: 800),
              child: BrandLogo(size: 104, light: true),
            ),
            const SizedBox(height: 28),
            Reveal(
              delay: const Duration(milliseconds: 350),
              child: Text(
                AppConfig.appName,
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: AppColors.onDeep,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Reveal(
              delay: const Duration(milliseconds: 500),
              child: Text(
                AppConfig.tagline,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.onDeepMuted,
                ),
              ),
            ),
            const SizedBox(height: 48),
            Reveal(
              delay: const Duration(milliseconds: 700),
              child: SizedBox(
                width: 120,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: const LinearProgressIndicator(
                    minHeight: 4,
                    color: AppColors.accent,
                    backgroundColor: Colors.white24,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
