// Read-only QA: parse the publication readback through the actual app models.
import 'dart:convert';
import 'dart:io';
import 'package:healthmate/features/nutrition/models/catalog_food_reader.dart';
import 'package:healthmate/features/nutrition/models/nutrition_models.dart';

Object? decodeValue(Map<String, dynamic> raw) {
  if (raw.containsKey('nullValue')) return null;
  if (raw.containsKey('booleanValue')) return raw['booleanValue'];
  if (raw.containsKey('integerValue')) {
    return int.parse(raw['integerValue'].toString());
  }
  if (raw.containsKey('doubleValue')) {
    return (raw['doubleValue'] as num).toDouble();
  }
  if (raw.containsKey('stringValue')) return raw['stringValue'];
  if (raw.containsKey('timestampValue')) return raw['timestampValue'];
  if (raw.containsKey('referenceValue')) return raw['referenceValue'];
  if (raw.containsKey('arrayValue')) {
    return [
      for (final value in (raw['arrayValue']['values'] as List? ?? []))
        decodeValue(Map<String, dynamic>.from(value as Map)),
    ];
  }
  if (raw.containsKey('mapValue')) {
    return {
      for (final entry in (raw['mapValue']['fields'] as Map? ?? {}).entries)
        entry.key as String: decodeValue(
          Map<String, dynamic>.from(entry.value as Map),
        ),
    };
  }
  throw const FormatException(
    'Unsupported Firestore value in catalog readback.',
  );
}

void main(List<String> args) {
  if (args.length != 2) {
    throw ArgumentError('Pass after-foods.json and reviewed manifest.json.');
  }
  final docs = jsonDecode(File(args[0]).readAsStringSync()) as List;
  final manifest = jsonDecode(File(args[1]).readAsStringSync()) as Map;
  final planned = {
    for (final row in manifest['updates'] as List)
      row['id'] as String: row as Map,
  };
  var enriched = 0, checkedValues = 0;
  for (final raw in docs) {
    final doc = Map<String, dynamic>.from(raw as Map);
    final id = (doc['name'] as String).split('/').last;
    final data =
        decodeValue({
              'mapValue': {'fields': doc['fields']},
            })
            as Map<String, dynamic>;
    final food = readCatalogFood(id, data);
    if (!food.hasNutritionData) {
      throw StateError('Catalog identity/macros unreadable: $id');
    }
    final patch = planned[id]?['patch'] as Map?;
    if (patch == null) continue;
    final snapshot = MealItemSnapshot.fromData(
      MealItemSnapshot.fromCatalog(food, 250).toData(),
    );
    for (final entry in patch.entries) {
      if (!(entry.key as String).startsWith('extraNutrientsPer100g.')) continue;
      final key = (entry.key as String).split('.').last;
      final expected = (entry.value as num).toDouble();
      final read = food.nutritionPer100g.extraNutrients[key];
      final restored = snapshot.nutrition.extraNutrients[key];
      if (read == null ||
          (read - expected).abs() > .000001 ||
          restored == null ||
          (restored - expected * 2.5).abs() > .000001) {
        throw StateError('Micronutrient/portion snapshot mismatch: $id/$key');
      }
      checkedValues++;
    }
    enriched++;
  }
  if (enriched != planned.length) {
    throw StateError('Incomplete publication readback.');
  }
  stdout.writeln(
    jsonEncode({
      'documents': docs.length,
      'enrichedFoods': enriched,
      'nutrientValuesChecked': checkedValues,
      'portionSnapshotRoundTrips': enriched,
      'cloudWrites': 0,
    }),
  );
}
