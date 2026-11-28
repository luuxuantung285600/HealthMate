import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate/features/nutrition/data/bundled_food_photos.dart';
import 'package:healthmate/features/nutrition/models/catalog_food_reader.dart';
import 'package:healthmate/features/nutrition/models/food_visibility.dart';
import 'package:healthmate/features/nutrition/models/nutrition_models.dart';

void main() {
  final release =
      jsonDecode(
            File(
              'data/food_catalog/api-vietnam-2026-11-28.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final rows = (release['foods'] as List).cast<Map<String, dynamic>>();

  test('API foods use remote images without a bundled photo or app update', () {
    expect(rows, isNotEmpty);
    for (final row in rows) {
      final food = readCatalogFood(row['id'] as String, row);
      expect(food.hasNutritionData, isTrue);
      expect(const FoodVisibility().allows(food), isTrue);
      expect(food.photoMode, 'custom');
      expect(food.photo?.imageUrl, (row['photo'] as Map)['url']);
      expect(findFoodPhoto(food.id, food.name), isNull);
      expect(food.sourceLabel, row['sourceLabel']);
      expect(food.isEstimated, isTrue);
    }
  });

  test(
    'confirmed meal snapshots preserve API nutrition after catalog edits',
    () {
      for (final row in rows) {
        final food = readCatalogFood(row['id'] as String, row);
        final saved = MealItemSnapshot.fromCatalog(food, 150).toData();
        final edited = readCatalogFood(food.id, {...row, 'kcalPer100g': 1});
        final restored = MealItemSnapshot.fromData(
          Map<String, dynamic>.from(saved),
        );
        expect(restored.nutrition.kcal, closeTo(food.forGrams(150).kcal, 1e-9));
        expect(restored.nutrition.kcal, isNot(edited.forGrams(150).kcal));
        expect(restored.sourceLabel, food.sourceLabel);
        expect(restored.isEstimated, isTrue);
      }
    },
  );
}
