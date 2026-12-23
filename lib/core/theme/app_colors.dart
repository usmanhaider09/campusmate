import 'package:flutter/material.dart';

/// CampusMate palette: "Deep teal on warm cream".
///
/// * Warm cream is the page background, white is for cards.
/// * Deep teal is the brand colour (buttons, navigation, hero cards).
/// * Soft tints give each feature its own calm identity:
///   mint = attendance / success, lavender = assignments,
///   sky = classes / info, butter = reminders / warnings,
///   rose = high priority / critical. Always pair a tint with its own
///   ink colour (see [AppTint]) so text stays readable in light and dark.
/// * Green, amber and red are only for status text and icons.
///
/// Never hard-code colours in screens; use these or Theme.of(context).
class AppColors {
  AppColors._();

  // Brand
  static const Color primary = Color(0xFF344C50); // Deep Teal
  static const Color primaryDeep = Color(0xFF344C50);

  /// Butter. Used ON teal surfaces (logo, progress bars, highlight buttons).
  static const Color accent = Color(0xFFF6E4A8);

  /// Dark butter that is readable on light backgrounds (icons, small text).
  static const Color accentInk = Color(0xFF7A5A00);

  /// Text and icons placed on teal surfaces (hero cards, splash, welcome).
  static const Color onDeep = Color(0xFFFFFFFF);
  static const Color onDeepMuted = Color(0xFFC9D6D8);

  // Status (attendance safe / warning / critical, overdue, etc.)
  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFDC2626);

  // Light theme
  static const Color lightBackground = Color(0xFFF5F1EC); // Warm Cream
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightText = Color(0xFF263638); // Charcoal
  // Slightly darker than the swatch (#747B7D) so small text passes 4.5:1.
  static const Color lightTextSecondary = Color(0xFF4A5558);
  static const Color lightBorder = Color(0xFFE4DED4);
  static const Color lightSnackBar = Color(0xFF344C50);

  // Dark theme
  static const Color darkPrimary = Color(0xFF8FC1C6);
  static const Color darkBackground = Color(0xFF111A1C);
  static const Color darkSurface = Color(0xFF1A2628);
  static const Color darkText = Color(0xFFECF1F1);
  static const Color darkTextSecondary = Color(0xFFB8C4C6);
  static const Color darkBorder = Color(0xFF2B3A3D);
  static const Color darkDanger = Color(0xFFF87171);
  static const Color darkSnackBar = Color(0xFF263638);

  /// Colours a student can pick for a course.
  static const List<Color> courseColors = [
    Color(0xFF2F5BD3), // blue
    Color(0xFF0F8B8D), // teal
    Color(0xFFE07A3F), // orange
    Color(0xFFC2487A), // rose
    Color(0xFF7C4DDB), // violet
    Color(0xFF2E8B57), // green
    Color(0xFFB8860B), // dark gold
    Color(0xFF5B6475), // slate
  ];
}

/// A soft background colour together with the text/icon colour that is
/// readable on it. Picks the light or dark version automatically.
class AppTint {
  const AppTint._(this._light, this._lightInk, this._dark, this._darkInk);

  final Color _light;
  final Color _lightInk;
  final Color _dark;
  final Color _darkInk;

  Color background(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _dark : _light;

  Color ink(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _darkInk : _lightInk;
}

class AppTints {
  AppTints._();

  /// Attendance and success.
  static const mint = AppTint._(
    Color(0xFFD8E9DF),
    Color(0xFF2D6A4F),
    Color(0xFF1F3A30),
    Color(0xFFA9DCC0),
  );

  /// Assignments.
  static const lavender = AppTint._(
    Color(0xFFE9E2F5),
    Color(0xFF5B4A8B),
    Color(0xFF2D2742),
    Color(0xFFCDBFF0),
  );

  /// Classes and schedule.
  static const sky = AppTint._(
    Color(0xFFC9DDF0),
    Color(0xFF2B5E8C),
    Color(0xFF1E3448),
    Color(0xFFA9CCEB),
  );

  /// Important reminders.
  static const butter = AppTint._(
    Color(0xFFF6E4A8),
    Color(0xFF7A5A00),
    Color(0xFF3A3320),
    Color(0xFFF2DA8C),
  );

  /// High priority, overdue and critical states (soft peach-rose).
  static const rose = AppTint._(
    Color(0xFFF6D9D4),
    Color(0xFF9B2C2C),
    Color(0xFF3F2326),
    Color(0xFFF5B5AE),
  );
}

/// Green / amber / red for status text and icons (safe, warning, critical).
/// Darker in light mode and brighter in dark mode so they stay readable.
class StatusColors {
  StatusColors._();

  static bool _dark(BuildContext c) =>
      Theme.of(c).brightness == Brightness.dark;

  static Color success(BuildContext c) =>
      _dark(c) ? const Color(0xFF4ADE80) : const Color(0xFF15803D);

  static Color warning(BuildContext c) =>
      _dark(c) ? const Color(0xFFFBBF24) : const Color(0xFFB45309);

  static Color danger(BuildContext c) =>
      _dark(c) ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
}
