import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Fraunces (serif) for large headings, Manrope for everything else.
/// Body text is medium weight and small text is bold so it stays readable.
class AppTypography {
  AppTypography._();

  static TextTheme textTheme(Color primary, Color secondary) {
    TextStyle serif(double size, FontWeight weight) => GoogleFonts.fraunces(
      fontSize: size,
      fontWeight: weight,
      color: primary,
      height: 1.15,
      letterSpacing: -0.4,
    );

    TextStyle sans(double size, FontWeight weight, [Color? color]) =>
        GoogleFonts.manrope(
          fontSize: size,
          fontWeight: weight,
          color: color ?? primary,
          height: 1.45,
        );

    return TextTheme(
      displaySmall: serif(34, FontWeight.w600),
      headlineMedium: serif(28, FontWeight.w600),
      headlineSmall: serif(23, FontWeight.w600),
      titleLarge: serif(20, FontWeight.w600),
      titleMedium: sans(16, FontWeight.w700),
      titleSmall: sans(14, FontWeight.w700),
      bodyLarge: sans(16, FontWeight.w500),
      bodyMedium: sans(14.5, FontWeight.w500),
      bodySmall: sans(12.5, FontWeight.w600, secondary),
      labelLarge: sans(14, FontWeight.w700),
      labelMedium: sans(12.5, FontWeight.w700, secondary),
      labelSmall: sans(11.5, FontWeight.w700, secondary),
    );
  }
}
