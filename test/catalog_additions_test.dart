import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate/features/nutrition/data/bundled_vietnamese_foods.dart';
import 'package:healthmate/features/nutrition/data/bundled_food_photos.dart';
import 'package:healthmate/features/nutrition/models/nutrition_models.dart';

void main() {
  final sources =
      [
            'vietnamese-foods',
            'usda-sr-legacy',
            'usda-current',
            'catalog-additions-2026-11-19',
          ]
          .map((name) => File('assets/nutrition/$name.json').readAsStringSync())
          .toList();
  final rows = (jsonDecode(sources[3]) as Map)['foods'] as List;
  test(
    'all 500 additions retain nutrition, recipes, sources and matching images without duplicate USDA IDs',
    () {
      final before = decodeBundledFoodCatalog(sources.take(3).toList());
      final foods = decodeBundledFoodCatalog(sources);
      expect(rows, hasLength(500));
      expect(foods.map((f) => f.id).toSet().length, foods.length);
      final oldIds = before.map((f) => f.id).toSet();
      expect(
        foods.length,
        before.length + rows.where((r) => !oldIds.contains(r['id'])).length,
      );
      for (final raw in rows) {
        final food = foods.singleWhere((f) => f.id == raw['id']);
        expect(food.name, raw['name']);
        expect(food.hasNutritionData, isTrue);
        expect(food.nutritionPer100g.kcal, raw['kcalPer100g']);
        expect(food.sourceLabel, raw['sourceLabel']);
        expect(food.isEstimated, isTrue);
        expect(findFoodPhoto(food.id, food.name), isNotNull);
        if (raw['fdcId'] != null) expect(food.dataSource, FoodDataSource.usda);
        if (raw['sourceDetails']['method'] == 'recipe_estimate') {
          expect(food.recipeIngredients, isNotEmpty);
        }
      }
    },
  );
  test(
    'missing, damaged, invalid-nutrition and duplicate optional releases leave every baseline row intact',
    () {
      final baseline = decodeBundledFoodCatalog(sources.take(3).toList());
      final variants = <String>['', '{broken'];
      for (final bad in [null, -1, 'unknown', double.nan]) {
        final altered = jsonDecode(sources[3]) as Map;
        (altered['foods'] as List).last['kcalPer100g'] =
            bad is double && bad.isNaN ? 'NaN' : bad;
        variants.add(jsonEncode(altered));
      }
      final duplicate = jsonDecode(sources[3]) as Map;
      (duplicate['foods'] as List).add((duplicate['foods'] as List).first);
      variants.add(jsonEncode(duplicate));
      for (final text in variants) {
        final actual = decodeBundledFoodCatalog([...sources.take(3), text]);
        expect(
          actual.map((f) => (f.id, f.name, f.nutritionPer100g.kcal)),
          baseline.map((f) => (f.id, f.name, f.nutritionPer100g.kcal)),
        );
      }
    },
  );
}
