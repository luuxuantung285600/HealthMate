import 'package:flutter/material.dart';

import '../../features/nutrition/models/nutrition_models.dart';
import 'app_icons.dart';

/// Meal identity uses unified Phosphor icons and warm semantic accents.
abstract final class AppMealVisuals {
  static Color color(BuildContext context, MealType type) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return switch (type) {
      MealType.breakfast =>
        isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
      MealType.lunch =>
        isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
      MealType.dinner =>
        isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C),
      MealType.snack =>
        isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED),
    };
  }

  static IconData icon(MealType type) => switch (type) {
    MealType.breakfast => AppIcons.egg,
    MealType.lunch => AppIcons.bowlFood,
    MealType.dinner => AppIcons.utensils,
    MealType.snack => AppIcons.cookie,
  };
}
