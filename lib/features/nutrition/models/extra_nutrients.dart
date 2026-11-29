import 'dart:convert';

enum ExtraNutrient {
  sugar('Đường', 'g', 2000),
  saturatedFat('Béo bão hòa', 'g', 2000),
  sodium('Natri', 'mg', 100000),
  potassium('Kali', 'mg', 100000),
  calcium('Canxi', 'mg', 100000),
  iron('Sắt', 'mg', 10000),
  vitaminC('Vitamin C', 'mg', 100000),
  cholesterol('Cholesterol', 'mg', 100000),
  // Append only: the first eight positions belong to historical snapshots.
  vitaminA('Vitamin A (RAE)', 'mcg', 1000000),
  vitaminARetinol('Vitamin A (retinol)', 'mcg', 1000000),
  vitaminB1('Vitamin B1', 'mg', 1000000),
  vitaminB2('Vitamin B2', 'mg', 1000000),
  vitaminB3('Vitamin B3 / PP (niacin)', 'mg', 1000000),
  vitaminB5('Vitamin B5', 'mg', 1000000),
  vitaminB6('Vitamin B6', 'mg', 1000000),
  folate('Vitamin B9 (folat tổng)', 'mcg', 1000000),
  folicAcid('Axit folic', 'mcg', 1000000),
  vitaminB12('Vitamin B12', 'mcg', 1000000),
  vitaminD('Vitamin D (D2 + D3)', 'mcg', 1000000),
  vitaminE('Vitamin E (alpha-tocopherol)', 'mg', 1000000),
  vitaminK('Vitamin K1', 'mcg', 1000000),
  biotin('Vitamin B7 / H (biotin)', 'mcg', 1000000),
  magnesium('Magie', 'mg', 1000000),
  phosphorus('Phốt pho', 'mg', 1000000),
  zinc('Kẽm', 'mg', 1000000),
  copper('Đồng', 'mg', 1000000),
  manganese('Mangan', 'mg', 1000000),
  selenium('Selen', 'mcg', 1000000),
  iodine('Iod', 'mcg', 1000000),
  alphaCarotene('Alpha-caroten', 'mcg', 1000000),
  betaCarotene('Beta-caroten', 'mcg', 1000000),
  lycopene('Lycopen', 'mcg', 1000000);

  const ExtraNutrient(this.label, this.unit, this.maximum);
  final String label, unit;
  final double maximum;

  String get group => switch (this) {
    sugar || saturatedFat || cholesterol => 'Thành phần khác',
    sodium ||
    potassium ||
    calcium ||
    iron ||
    magnesium ||
    phosphorus ||
    zinc ||
    copper ||
    manganese ||
    selenium ||
    iodine => 'Khoáng chất',
    alphaCarotene || betaCarotene || lycopene => 'Carotenoid',
    _ => 'Vitamin',
  };
}

Map<String, double> readExtraNutrients(Object? raw) {
  if (raw is String) {
    try {
      final vector = jsonDecode(raw);
      if (vector is! List ||
          (vector.length != 8 &&
              vector.length != ExtraNutrient.values.length)) {
        return const {};
      }
      raw = {
        for (final n in ExtraNutrient.values.take(vector.length))
          n.name: vector[n.index],
      };
    } catch (_) {
      return const {};
    }
  }
  if (raw is! Map) return const {};
  return {
    for (final n in ExtraNutrient.values)
      if (raw[n.name] case final num v
          when v.isFinite && v >= 0 && v <= n.maximum)
        n.name: v.toDouble(),
  };
}

/// Fixed order/units, 6 decimal places, null=unknown. One bounded Rules regex
/// validates this versioned wire representation even with six ingredients.
String encodeExtraNutrients(Map<String, double> values) {
  final extended = ExtraNutrient.values
      .skip(8)
      .any((n) => values.containsKey(n.name));
  final nutrients = extended
      ? ExtraNutrient.values
      : ExtraNutrient.values.take(8);
  return '[${nutrients.map((n) {
    final value = values[n.name];
    if (value == null) return 'null';
    return (value == 0 ? 0.0 : value).toStringAsFixed(6);
  }).join(',')}]';
}

Map<String, double> scaleExtras(Map<String, double> values, double factor) => {
  for (final e in values.entries) e.key: e.value * factor,
};

// A sum is known only when every contributing ingredient has that nutrient.
Map<String, double> sumExtras(Map<String, double> a, Map<String, double> b) => {
  for (final key in a.keys)
    if (b.containsKey(key)) key: a[key]! + b[key]!,
};
