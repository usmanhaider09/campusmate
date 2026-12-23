import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'brand_mark.dart';

/// The CampusMate "CM" logo tile.
///
/// Default: teal tile with a butter C and a white M (for light surfaces).
/// [light]: butter tile with a teal mark, for use on teal backgrounds.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 88, this.light = false});

  final double size;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      label: 'CampusMate logo',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: light ? AppColors.accent : AppColors.primaryDeep,
          borderRadius: BorderRadius.circular(size * 0.28),
          // A hairline keeps the teal tile visible on the dark background.
          border: (!light && isDark)
              ? Border.all(color: AppColors.darkBorder)
              : null,
          boxShadow: light
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: BrandMark(
            size: size,
            zoom: 1.12,
            ring: light ? AppColors.primaryDeep : AppColors.accent,
            letter: light ? AppColors.primaryDeep : AppColors.onDeep,
          ),
        ),
      ),
    );
  }
}
