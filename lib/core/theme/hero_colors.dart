import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Colours for the big "hero" cards (Up next, Workload, Semester, GPA,
/// Attendance, Profile). They sit on the cream page as a soft sky-blue
/// card with dark text, like the Figma palette.
///
/// To make every hero card plain white instead, change the light
/// `background` below to `Color(0xFFFFFFFF)`.
class HeroColors {
  const HeroColors._({
    required this.background,
    required this.ink,
    required this.muted,
    required this.soft,
    required this.circle,
    required this.track,
    required this.accent,
    required this.onAccent,
  });

  final Color background;
  final Color ink;
  final Color muted;
  final Color soft;
  final Color circle;
  final Color track;
  final Color accent;
  final Color onAccent;

  static HeroColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _dark : _light;

  static const _light = HeroColors._(
    background: Color(0xFFC9DDF0),
    ink: AppColors.lightText,
    muted: Color(0xFF3F5560),
    soft: Color(0xA6FFFFFF),
    circle: Color(0x33FFFFFF),
    track: Color(0x2E344C50),
    accent: AppColors.primaryDeep,
    onAccent: AppColors.onDeep,
  );

  static const _dark = HeroColors._(
    background: Color(0xFF1E3448),
    ink: AppColors.darkText,
    muted: Color(0xFFB7C6D2),
    soft: Color(0x1FFFFFFF),
    circle: Color(0x0DFFFFFF),
    track: Color(0x33FFFFFF),
    accent: Color(0xFFA9CCEB),
    onAccent: AppColors.darkBackground,
  );
}
