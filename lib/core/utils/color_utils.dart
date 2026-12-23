import 'package:flutter/material.dart';

/// Same hue and saturation as [color], with a new lightness (0 to 1).
/// Used so any course colour stays readable behind or beside text.
Color shade(Color color, double lightness) =>
    HSLColor.fromColor(color).withLightness(lightness).toColor();
