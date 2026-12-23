import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'app_card.dart';

/// Colours for text, chips and bars that sit on a hero card.
/// Works in light and dark mode, with or without a tint.
class HeroStyle {
  const HeroStyle({
    required this.card,
    required this.strong,
    required this.muted,
    required this.chip,
    required this.track,
    required this.bar,
    required this.decor,
  });

  final Color card;
  final Color strong;
  final Color muted;
  final Color chip;
  final Color track;
  final Color bar;
  final Color decor;

  factory HeroStyle.of(BuildContext context, {AppTint? tint}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tinted = tint != null;
    final strong = scheme.onSurface;

    return HeroStyle(
      card: tint?.background(context) ?? scheme.surface,
      strong: strong,
      muted: strong.withValues(alpha: 0.72),
      chip: tinted
          ? Colors.white.withValues(alpha: dark ? 0.10 : 0.55)
          : scheme.primary.withValues(alpha: 0.08),
      track: strong.withValues(alpha: 0.12),
      bar: scheme.primary,
      decor: tinted
          ? Colors.white.withValues(alpha: dark ? 0.05 : 0.35)
          : scheme.primary.withValues(alpha: 0.05),
    );
  }
}

/// The big summary card at the top of a screen. Light surface (white, or a
/// soft tint), so text uses the normal charcoal colour.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.builder,
    this.tint,
    this.onTap,
    this.radius = 28,
    this.padding = const EdgeInsets.all(AppSpacing.lg - 2),
    this.decorSize = 150,
  });

  final Widget Function(BuildContext context, HeroStyle style) builder;
  final AppTint? tint;
  final VoidCallback? onTap;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double decorSize;

  @override
  Widget build(BuildContext context) {
    final style = HeroStyle.of(context, tint: tint);

    return AppCard(
      color: style.card,
      radius: radius,
      padding: padding,
      onTap: onTap,
      child: Stack(
        children: [
          Positioned(
            right: -decorSize * 0.27,
            top: -decorSize * 0.33,
            child: Container(
              height: decorSize,
              width: decorSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: style.decor,
              ),
            ),
          ),
          SizedBox(width: double.infinity, child: builder(context, style)),
        ],
      ),
    );
  }
}
