import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../models/catalog_food_reader.dart';
import '../models/nutrition_models.dart';
import '../models/food_catalog_search.dart';
import '../models/extra_nutrients.dart';

Future<List<FoodCatalogItem>> loadBundledVietnameseFoods({
  AssetBundle? bundle,
}) async {
  final assets = bundle ?? rootBundle;
  final sources = await Future.wait([
    assets.loadString('assets/nutrition/vietnamese-foods.json'),
    assets.loadString('assets/nutrition/usda-sr-legacy.json').catchError((_) {
      if (kDebugMode) debugPrint('HM_FOOD_CATALOG supplement unavailable');
      return '';
    }),
    assets.loadString('assets/nutrition/usda-current.json').catchError((_) {
      if (kDebugMode) {
        debugPrint('HM_FOOD_CATALOG current reference unavailable');
      }
      return '';
    }),
    assets
        .loadString('assets/nutrition/catalog-additions-2026-11-19.json')
        .catchError((_) => ''),
    assets
        .loadString('assets/nutrition/micronutrients-2026-11-29.json')
        .catchError((_) => ''),
  ]);
  return compute(decodeBundledFoodCatalog, sources);
}

@visibleForTesting
List<FoodCatalogItem> decodeBundledFoodCatalog(List<String> sources) {
  Map<String, dynamic> micronutrients = {};
  if (sources.length > 4) {
    try {
      final overlay = jsonDecode(sources[4]) as Map<String, dynamic>;
      if (overlay['version'] == 2 && overlay['basis'] == 'per_100g') {
        micronutrients = Map<String, dynamic>.from(overlay['foods'] as Map);
      }
    } catch (_) {
      // Missing/damaged evidence cannot discard the original food catalog.
    }
  }
  Map<String, dynamic> enrich(Map<String, dynamic> raw) {
    final supplement = micronutrients[raw['id']];
    if (supplement is! Map || supplement['identity'] is! Map) return raw;
    final identity = supplement['identity'] as Map;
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
    if (!keys.every(
      (key) => identity.containsKey(key) && identity[key] == raw[key],
    )) {
      return raw;
    }
    return {
      ...raw,
      'extraNutrientsPer100g': {
        ...readExtraNutrients(supplement['extraNutrientsPer100g']),
        ...readExtraNutrients(raw['extraNutrientsPer100g']),
      },
    };
  }

  final json = jsonDecode(sources[0]) as Map<String, dynamic>;
  var dietary = <String, dynamic>{};
  var ingredients = <String, dynamic>{};
  var supplement = <FoodCatalogItem>[];
  try {
    final expansion = jsonDecode(sources[1]) as Map<String, dynamic>;
    final parsed = [
      for (final raw in expansion['foods'] as List)
        readCatalogFood(
          (raw as Map)['id'] as String,
          enrich(Map<String, dynamic>.from(raw)),
        ),
    ];
    dietary = Map<String, dynamic>.from(expansion['localDietaryClass'] as Map);
    ingredients = Map<String, dynamic>.from(
      expansion['localIngredients'] as Map? ?? {},
    );
    supplement = parsed;
  } catch (_) {
    dietary = {};
    ingredients = {};
    // Retain the base catalog if the optional reference asset is damaged.
    // Missing diet metadata stays unknown rather than guessing ingredients.
    if (kDebugMode) {
      debugPrint('HM_FOOD_CATALOG supplement could not be decoded');
    }
  }
  var current = <FoodCatalogItem>[];
  // Optional datasets fail independently, so one corrupt asset cannot discard
  // another valid reference set or the base Vietnamese catalog.
  if (sources.length > 2) {
    try {
      final expansion = jsonDecode(sources[2]) as Map<String, dynamic>;
      current = [
        for (final raw in expansion['foods'] as List)
          readCatalogFood(
            (raw as Map)['id'] as String,
            enrich(Map<String, dynamic>.from(raw)),
          ),
      ];
    } catch (_) {
      if (kDebugMode) {
        debugPrint('HM_FOOD_CATALOG current reference could not be decoded');
      }
    }
  }
  final referenceCatalog = <String, FoodCatalogItem>{
    for (final raw in json['foods'] as List)
      raw['id'] as String: readCatalogFood(
        raw['id'] as String,
        enrich(Map<String, dynamic>.from(raw as Map)),
      ),
  };
  final foods = <FoodCatalogItem>[
    for (final raw in json['foods'] as List)
      readCatalogFood(
        (raw as Map)['id'] as String,
        enrich({
          ...Map<String, dynamic>.from(raw),
          'dietaryClass': dietary[raw['id']] ?? raw['dietaryClass'],
          if (ingredients[raw['id']] is Map)
            ...Map<String, dynamic>.from(ingredients[raw['id']] as Map),
        }),
        ingredientCatalog: referenceCatalog,
      ),
    ...supplement,
    ...current,
  ];
  final byId = {for (final food in foods) food.id: food};
  if (sources.length > 3) {
    try {
      final additions = jsonDecode(sources[3]) as Map<String, dynamic>;
      // Parse the whole optional dataset before applying it; a damaged row
      // must not leave a partially installed release. Reviewed USDA IDs
      // replace their reference rows instead of appearing twice in search.
      final parsed = <FoodCatalogItem>[];
      final ids = <String>{};
      for (final raw in additions['foods'] as List) {
        final row = enrich(Map<String, dynamic>.from(raw as Map));
        final id = row['id'];
        if (id is! String ||
            id.isEmpty ||
            !ids.add(id) ||
            row['name'] is! String ||
            (row['name'] as String).trim().isEmpty ||
            (row['name'] as String).length > 100 ||
            row['sourceLabel'] is! String ||
            (row['sourceLabel'] as String).isEmpty ||
            row['servingBasis'] != 'per_100g' ||
            row['unit'] != 'g') {
          throw const FormatException('Invalid catalog addition identity');
        }
        for (final key in [
          'kcalPer100g',
          'proteinGPer100g',
          'carbsGPer100g',
          'fatGPer100g',
        ]) {
          final value = row[key];
          if (value is! num ||
              !value.isFinite ||
              value < 0 ||
              value > (key == 'kcalPer100g' ? 1000 : 100)) {
            throw const FormatException('Invalid catalog addition nutrition');
          }
        }
        parsed.add(
          readCatalogFood(id, row, ingredientCatalog: referenceCatalog),
        );
      }
      for (final food in parsed) {
        byId[food.id] = food;
      }
    } catch (_) {
      if (kDebugMode) debugPrint('HM_FOOD_CATALOG photo additions unavailable');
    }
  }
  return byId.values.toList()..sort(compareCatalogFoods);
}
