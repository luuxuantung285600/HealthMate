import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate/features/nutrition/data/bundled_vietnamese_foods.dart';
import 'package:healthmate/features/nutrition/models/extra_nutrients.dart';
import 'package:healthmate/features/nutrition/models/nutrition_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'wire is append-only, accepts legacy 8 and exact extended length only',
    () {
      final schema =
          jsonDecode(
                File(
                  'data/food_catalog/micronutrient-schema.json',
                ).readAsStringSync(),
              )
              as Map;
      final defs = schema['nutrients'] as List;
      expect(
        ExtraNutrient.values.map((n) => n.name),
        defs.map((n) => n['key']),
      );
      for (final n in ExtraNutrient.values) {
        expect(n.unit, defs[n.index]['unit']);
        expect(n.maximum, defs[n.index]['maximum']);
      }
      expect(readExtraNutrients('[0,null,12,null,null,null,null,null]'), {
        'sugar': 0.0,
        'sodium': 12.0,
      });
      expect(jsonDecode(encodeExtraNutrients({'sodium': 12})), hasLength(8));
      final extended = encodeExtraNutrients({
        'sodium': 12,
        'vitaminD': 0,
        'vitaminB12': .0001,
      });
      expect(jsonDecode(extended), hasLength(32));
      expect(readExtraNutrients(extended), {
        'sodium': 12.0,
        'vitaminD': 0.0,
        'vitaminB12': .0001,
      });
      expect(readExtraNutrients('[1,2,3,4,5,6,7,8,9]'), isEmpty);
      expect(
        readExtraNutrients({'vitaminD': -1, 'vitaminE': '3', 'unknown': 3}),
        isEmpty,
      );
    },
  );
  test(
    'micronutrients survive portion conversion and historical snapshots stay unknown',
    () {
      const food = FoodCatalogItem(
        id: 'test',
        name: 'Test',
        category: 'Test',
        servingBasis: ServingBasis.per100g,
        kcalPer100g: 100,
        proteinGPer100g: 5,
        carbsGPer100g: 10,
        fatGPer100g: 4,
        extraNutrientsPer100g: {'vitaminD': 2, 'vitaminB12': .1, 'iodine': 0},
        sourceLabel: 'Fixture',
        isEstimated: true,
      );
      final item = MealItemSnapshot.fromCatalog(food, 250);
      final saved = MealItemSnapshot.fromData(item.toData());
      expect(saved.nutrition.extraNutrients, {
        'vitaminD': 5.0,
        'vitaminB12': .25,
        'iodine': 0.0,
      });
      final old = Map<String, dynamic>.from(item.toData())
        ..remove('nutrientVectorV1');
      expect(MealItemSnapshot.fromData(old).nutrition.extraNutrients, isEmpty);
      expect(sumExtras({'vitaminD': 1, 'iodine': 0}, {'iodine': 0}), {
        'iodine': 0.0,
      });
    },
  );
  test(
    'exact-source overlay cannot overwrite values, cross identity, or damage base catalog',
    () {
      final base =
          jsonDecode(
                File(
                  'assets/nutrition/vietnamese-foods.json',
                ).readAsStringSync(),
              )
              as Map;
      final row = (base['foods'] as List).first as Map;
      const keys = [
        'name',
        'sourceLabel',
        'servingBasis',
        'unit',
        'kcalPer100g',
        'proteinGPer100g',
        'carbsGPer100g',
        'fatGPer100g',
      ];
      final identity = {for (final key in keys) key: row[key]};
      String overlay(Map<String, dynamic> id) => jsonEncode({
        'version': 2,
        'basis': 'per_100g',
        'foods': {
          row['id']: {
            'identity': id,
            'extraNutrientsPer100g': {'vitaminD': 3, 'sodium': 99999},
          },
        },
      });
      final raw = jsonEncode(base);
      final loaded = decodeBundledFoodCatalog([
        raw,
        '',
        '',
        '',
        overlay(identity),
      ]);
      final food = loaded.singleWhere((f) => f.id == row['id']);
      expect(food.nutritionPer100g.extraNutrients['vitaminD'], 3);
      if ((row['extraNutrientsPer100g'] as Map?)?.containsKey('sodium') ==
          true) {
        expect(
          food.nutritionPer100g.extraNutrients['sodium'],
          row['extraNutrientsPer100g']['sodium'],
        );
      }
      final changed = decodeBundledFoodCatalog([
        raw,
        '',
        '',
        '',
        overlay({...identity, 'unit': 'ml'}),
      ]);
      expect(
        changed
            .singleWhere((f) => f.id == row['id'])
            .nutritionPer100g
            .extraNutrients
            .containsKey('vitaminD'),
        false,
      );
      expect(
        decodeBundledFoodCatalog([raw, '', '', '', 'broken']),
        hasLength((base['foods'] as List).length),
      );
    },
  );
  test(
    'real sourced data loads including VDD unit conversion and no invented recipe nutrients',
    () async {
      final foods = await loadBundledVietnameseFoods();
      FoodCatalogItem food(String id) => foods.singleWhere((f) => f.id == id);
      final rice = food('vn2007-1001').nutritionPer100g.extraNutrients;
      expect(rice['calcium'], 32);
      expect(rice['copper'], .28); // VDD 280 mcg / 1000 = .28 mg.
      expect(rice['vitaminB1'], .14);
      expect(rice['vitaminD'], 0);
      expect(rice.containsKey('vitaminA'), false); // Retinol is not RAE.
      expect(
        food(
          'vn-pho-bo',
        ).nutritionPer100g.extraNutrients.containsKey('vitaminD'),
        false,
      );
      expect(
        food(
          'usda-sr-171501',
        ).nutritionPer100g.extraNutrients.containsKey('vitaminB12'),
        true,
      );
      expect(
        food(
          'hao-hao-tom-chua-cay-75g',
        ).forGrams(75).extraNutrients['saturatedFat'],
        closeTo(7.2, .000001),
      );
    },
  );
}
