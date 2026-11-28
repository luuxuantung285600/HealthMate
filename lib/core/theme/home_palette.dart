import 'package:flutter/material.dart';
import 'app_theme.dart';
import 'reference_palette.dart';

/// Shared black/white canvas and neutral nutrition tones for every app flow.
abstract final class HomePalette {
  static Color background(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? Colors.black
      : Colors.white;
  static const protein = ReferencePalette.protein;
  static const carbs = ReferencePalette.carb;
  static const fat = ReferencePalette.fat;
  static MacroPalette macros(BuildContext context) =>
      ReferencePalette.macros(context);

  static final light = AppTheme.light;
  static final dark = AppTheme.dark;
  static ThemeData of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}
