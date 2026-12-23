import 'package:flutter/material.dart';

/// Layered shadows give cards a soft, lifted look. Use these instead of
/// writing BoxShadow by hand so the whole app feels consistent.
class AppShadows {
  AppShadows._();

  static List<BoxShadow> soft(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.30 : 0.04),
        blurRadius: 3,
        offset: const Offset(0, 1),
      ),
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.32 : 0.07),
        blurRadius: 24,
        spreadRadius: -4,
        offset: const Offset(0, 12),
      ),
    ];
  }

  static List<BoxShadow> lifted(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.35 : 0.06),
        blurRadius: 4,
        offset: const Offset(0, 2),
      ),
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.40 : 0.12),
        blurRadius: 32,
        spreadRadius: -4,
        offset: const Offset(0, 16),
      ),
    ];
  }

  /// A coloured glow, used under selected chips and primary buttons.
  static List<BoxShadow> glow(Color color, {double alpha = 0.35}) => [
    BoxShadow(
      color: color.withValues(alpha: alpha),
      blurRadius: 20,
      spreadRadius: -2,
      offset: const Offset(0, 8),
    ),
  ];
}
