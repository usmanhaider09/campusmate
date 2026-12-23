import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_shadows.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import 'onboarding_controller.dart';

class _OnboardPage {
  const _OnboardPage({
    required this.icon,
    required this.title,
    required this.body,
    required this.chipA,
    required this.chipB,
  });

  final IconData icon;
  final String title;
  final String body;
  final (IconData, String) chipA;
  final (IconData, String) chipB;
}

const _pages = [
  _OnboardPage(
    icon: Icons.auto_stories_rounded,
    title: 'Your whole semester, in one place',
    body: 'Courses, classes, deadlines and grades together, instead of scattered across notebooks and apps.',
    chipA: (Icons.menu_book_outlined, 'CS201 · Data Structures'),
    chipB: (Icons.schedule, 'Mon · 10:00'),
  ),
  _OnboardPage(
    icon: Icons.notifications_active_rounded,
    title: 'Never miss a class or a deadline',
    body: 'See what is next at a glance, and get a reminder before an assignment is due.',
    chipA: (Icons.assignment_outlined, 'Report due Friday'),
    chipB: (Icons.alarm, 'Reminder · 1 day before'),
  ),
  _OnboardPage(
    icon: Icons.insights_rounded,
    title: 'Know exactly where you stand',
    body: 'Track attendance, see how many classes you can safely miss, and estimate your GPA.',
    chipA: (Icons.fact_check_outlined, 'Attendance on track'),
    chipB: (Icons.trending_up, 'GPA estimate'),
  ),
];

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  bool get _isLast => _index == _pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref.read(onboardingDoneProvider.notifier).complete();
    if (mounted) context.go('/welcome');
  }

  void _next() {
    if (_isLast) {
      _finish();
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg - 4,
                AppSpacing.sm,
                AppSpacing.sm,
                0,
              ),
              child: Row(
                children: [
                  const BrandLogo(size: 40),
                  const Spacer(),
                  AnimatedOpacity(
                    opacity: _isLast ? 0 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: IgnorePointer(
                      ignoring: _isLast,
                      child: TextButton(
                        onPressed: _finish,
                        child: const Text('Skip'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) {
                  final page = _pages[i];
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg + 4,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _Illustration(page: page),
                          const SizedBox(height: AppSpacing.xl),
                          Reveal(
                            delay: const Duration(milliseconds: 150),
                            child: Text(
                              page.title,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineMedium,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md - 4),
                          Reveal(
                            delay: const Duration(milliseconds: 250),
                            child: Text(
                              page.body,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _pages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          height: 8,
                          width: i == _index ? 28 : 8,
                          decoration: BoxDecoration(
                            color: i == _index
                                ? scheme.primary
                                : scheme.outline,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: _isLast ? 'Get started' : 'Next',
                    icon: _isLast ? Icons.arrow_forward : Icons.chevron_right,
                    onPressed: _next,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Decorative artwork built from shapes: a big icon tile with two
/// "floating" chips that gently bob up and down.
class _Illustration extends StatefulWidget {
  const _Illustration({required this.page});

  final _OnboardPage page;

  @override
  State<_Illustration> createState() => _IllustrationState();
}

class _IllustrationState extends State<_Illustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final page = widget.page;

    return Reveal(
      scaleFrom: 0.85,
      slide: Offset.zero,
      duration: const Duration(milliseconds: 600),
      child: SizedBox(
        height: 290,
        width: 300,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              height: 260,
              width: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primary.withValues(alpha: 0.07),
              ),
            ),
            Container(
              height: 196,
              width: 196,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primary.withValues(alpha: 0.10),
              ),
            ),
            Container(
              height: 128,
              width: 128,
              decoration: BoxDecoration(
                color: AppColors.primaryDeep,
                borderRadius: BorderRadius.circular(38),
                boxShadow: AppShadows.glow(AppColors.primary, alpha: 0.40),
              ),
              child: Icon(page.icon, size: 60, color: AppColors.onDeep),
            ),
            AnimatedBuilder(
              animation: _float,
              builder: (context, child) => Positioned(
                top: 28 + 10 * _float.value,
                right: 0,
                child: child!,
              ),
              child: _FloatChip(icon: page.chipA.$1, text: page.chipA.$2),
            ),
            AnimatedBuilder(
              animation: _float,
              builder: (context, child) => Positioned(
                bottom: 30 + 10 * (1 - _float.value),
                left: 0,
                child: child!,
              ),
              child: _FloatChip(icon: page.chipB.$1, text: page.chipB.$2),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatChip extends StatelessWidget {
  const _FloatChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
        boxShadow: AppShadows.lifted(context),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: scheme.primary),
          const SizedBox(width: 8),
          Text(
            text,
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
