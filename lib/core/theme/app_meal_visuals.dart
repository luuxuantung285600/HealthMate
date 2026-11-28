import 'package:flutter/material.dart';

import '../../features/nutrition/models/nutrition_models.dart';
import 'app_icons.dart';

/// Meal identity uses distinct icons and labels on the shared neutral theme.
abstract final class AppMealVisuals {
  static Color color(BuildContext context, MealType type) {
    return Theme.of(context).colorScheme.primary;
  }

  static IconData icon(MealType type) => switch (type) {
    MealType.breakfast => AppIcons.coffee,
    MealType.lunch => AppIcons.sandwich,
    MealType.dinner => AppIcons.cookingPot,
    MealType.snack => AppIcons.cookie,
  };
}
