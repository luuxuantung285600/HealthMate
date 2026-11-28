import 'dart:convert';
import 'dart:io';

int expectedBundledCatalogCount() => {
  for (final name in [
    'vietnamese-foods',
    'usda-sr-legacy',
    'usda-current',
    'catalog-additions-2026-11-19',
  ])
    for (final row
        in (jsonDecode(File('assets/nutrition/$name.json').readAsStringSync())
                as Map)['foods']
            as List)
      row['id'] as String,
}.length;
