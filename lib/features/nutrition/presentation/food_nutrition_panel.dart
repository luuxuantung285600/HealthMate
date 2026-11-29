import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_icons.dart';
import '../../food_library/presentation/food_nutrition_text.dart';
import '../../journal/presentation/journal_nutrition_overview.dart';
import '../models/nutrition_models.dart';

/// Percentages describe macro energy (4/4/9), not the mass of the food.
class FoodNutritionPanel extends StatelessWidget {
  const FoodNutritionPanel({required this.value, super.key});
  final NutritionTotals value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = theme.brightness;
    final energy = value.proteinG * 4 + value.carbsG * 4 + value.fatG * 9;
    final known = value.hasCompleteMacros && energy.isFinite && energy > 0;
    final colors = [
      JournalMacroColors.protein(b),
      JournalMacroColors.carbs(b),
      JournalMacroColors.fat(b),
    ];
    final macros = [
      (
        'CHẤT ĐẠM',
        value.proteinG,
        value.proteinKnown,
        4,
        colors[0],
        AppIcons.zapFill,
      ),
      (
        'ĐƯỜNG BỘT',
        value.carbsG,
        value.carbsKnown,
        4,
        colors[1],
        AppIcons.wheatFill,
      ),
      (
        'CHẤT BÉO',
        value.fatG,
        value.fatKnown,
        9,
        colors[2],
        AppIcons.dropFill,
      ),
    ];
    final shares = [for (final m in macros) known ? m.$2 * m.$4 / energy : 0.0];
    final ring = Semantics(
      label: 'Năng lượng ${foodNumber(value.kcal)} kcal',
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension:
              96 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.8),
          child: CustomPaint(
            painter: _MacroRing(
              shares,
              theme.colorScheme.surfaceContainerHighest,
              colors,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    value.kcal.round().toString(),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    'kcal',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final amounts = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in macros.indexed)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: entry.$2.$5,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      known ? '${(shares[entry.$1] * 100).round()}%' : '—',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    macroAmount(entry.$2.$2, entry.$2.$3),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(entry.$2.$6, size: 12, color: entry.$2.$5),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          entry.$2.$1,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 300 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.35) {
          return Column(children: [ring, const SizedBox(height: 16), amounts]);
        }
        return Row(
          children: [
            ring,
            const SizedBox(width: 14),
            Expanded(child: amounts),
          ],
        );
      },
    );
  }
}

class _MacroRing extends CustomPainter {
  _MacroRing(this.shares, this.track, this.colors);
  final List<double> shares;
  final Color track;
  final List<Color> colors;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(5, 5, size.width - 10, size.height - 10);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.5
      ..strokeCap = StrokeCap.butt;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = track);
    var start = -math.pi / 2;
    for (var i = 0; i < shares.length; i++) {
      final sweep = shares[i] * math.pi * 2;
      if (sweep > 0) {
        canvas.drawArc(rect, start, sweep, false, paint..color = colors[i]);
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _MacroRing oldDelegate) =>
      oldDelegate.track != track ||
      List.generate(
        3,
        (i) => oldDelegate.colors[i] != colors[i],
      ).any((v) => v) ||
      List.generate(3, (i) => oldDelegate.shares[i] != shares[i]).any((v) => v);
}

String _extraFormatted(
  Map<String, double> extras,
  List<String> keys,
  String unit,
) {
  for (final k in keys) {
    final v = extras[k];
    if (v != null && v.isFinite) {
      return '${foodNumber(v)} $unit';
    }
  }
  return '–';
}

const _vitaminSpec = <(String, List<String>, String)>[
  ('Vitamin A', ['vitaminA', 'vitamin_a'], 'mcg'),
  ('Vitamin B1', ['vitaminB1', 'vitamin_b1', 'thiamin'], 'mg'),
  ('Vitamin B12', ['vitaminB12', 'vitamin_b12'], 'mcg'),
  ('Vitamin B2', ['vitaminB2', 'vitamin_b2', 'riboflavin'], 'mg'),
  ('Vitamin B5', ['vitaminB5', 'vitamin_b5', 'pantothenicAcid'], 'mg'),
  ('Vitamin B6', ['vitaminB6', 'vitamin_b6'], 'mg'),
  ('Vitamin B9', ['vitaminB9', 'vitamin_b9', 'folate'], 'mcg'),
  ('Vitamin C', ['vitaminC', 'vitamin_c'], 'mg'),
  ('Vitamin D', ['vitaminD', 'vitamin_d'], 'mcg'),
  ('Vitamin E', ['vitaminE', 'vitamin_e'], 'mg'),
  ('Vitamin H', ['vitaminH', 'vitamin_h', 'biotin'], 'mcg'),
  ('Vitamin K', ['vitaminK', 'vitamin_k'], 'mcg'),
  ('Vitamin PP', ['vitaminPP', 'vitamin_pp', 'niacin'], 'mg'),
];

const _mineralSpec = <(String, List<String>, String)>[
  ('Alpha caroten', ['alphaCarotene', 'alpha_carotene'], 'mcg'),
  ('Betacarotene', ['betaCarotene', 'beta_carotene'], 'mcg'),
  ('Canxi', ['calcium'], 'mg'),
  ('Đồng', ['copper'], 'mcg'),
  ('Folat', ['folate', 'vitaminB9'], 'mcg'),
  ('Iod', ['iodine'], 'mcg'),
  ('Sắt', ['iron'], 'mg'),
  ('Lycopen', ['lycopene'], 'mcg'),
  ('Magie', ['magnesium'], 'mg'),
  ('Mangan', ['manganese'], 'mg'),
  ('Phốt pho', ['phosphorus'], 'mg'),
  ('Kali', ['potassium'], 'mg'),
  ('Selen', ['selenium'], 'mcg'),
  ('Kẽm', ['zinc'], 'mg'),
];

Future<void> showFoodNutritionSheet(
  BuildContext context, {
  required NutritionTotals value,
  required String quantityLabel,
  required bool isEstimated,
}) {
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;
  final extras = value.extraNutrients;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: isDark ? const Color(0xFF171622) : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .88,
        child: SingleChildScrollView(
          key: const ValueKey('food-nutrition-sheet'),
          padding: const EdgeInsets.fromLTRB(22, 4, 22, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FoodNutritionPanel(value: value),
              const SizedBox(height: 24),
              Text(
                'Giá trị dinh dưỡng',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Cho $quantityLabel${isEstimated ? ' · Ước tính' : ''}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              _NutrientRow(
                'Năng lượng',
                '${foodNumber(value.kcal)} kcal',
                boldLabel: true,
              ),
              _NutrientRow(
                'Đường bột (carb)',
                macroAmount(value.carbsG, value.carbsKnown),
                boldLabel: true,
                showDivider: false,
              ),
              _NutrientRow(
                'Chất xơ',
                value.fiberKnown ? '${foodNumber(value.fiberG)} g' : '–',
                indent: true,
                showDivider: false,
              ),
              _NutrientRow(
                'Đường',
                _extraFormatted(extras, const ['sugar'], 'g'),
                indent: true,
              ),
              _NutrientRow(
                'Chất béo (fat)',
                macroAmount(value.fatG, value.fatKnown),
                boldLabel: true,
                showDivider: extras['saturatedFat'] == null,
              ),
              if (extras['saturatedFat'] != null)
                _NutrientRow(
                  'Béo bão hòa',
                  '${foodNumber(extras['saturatedFat']!)} g',
                  indent: true,
                ),
              _NutrientRow(
                'Chất đạm (protein)',
                macroAmount(value.proteinG, value.proteinKnown),
                boldLabel: true,
              ),
              _NutrientRow(
                'Cholesterol',
                _extraFormatted(extras, const ['cholesterol'], 'mg'),
                boldLabel: true,
              ),
              _NutrientRow(
                'Muối',
                value.saltEquivalentG == null
                    ? '–'
                    : '${foodNumber(value.saltEquivalentG!)} g',
                boldLabel: true,
              ),
              if (extras['sodium'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: Text(
                    'Natri: ${foodNumber(extras['sodium']!)} mg (Muối quy đổi = natri × 2,5 / 1.000).',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              Text(
                'Vitamin',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              for (final (label, keys, unit) in _vitaminSpec)
                _NutrientRow(
                  label,
                  _extraFormatted(extras, keys, unit),
                  indent: true,
                  showDivider: false,
                  compact: true,
                ),
              const SizedBox(height: 10),
              Divider(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 14),
              Text(
                'Khoáng chất',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              for (final (label, keys, unit) in _mineralSpec)
                _NutrientRow(
                  label,
                  _extraFormatted(extras, keys, unit),
                  indent: true,
                  showDivider: false,
                  compact: true,
                ),
              const SizedBox(height: 16),
              Text(
                'Tỷ lệ trên biểu đồ tính theo năng lượng từ đạm, đường bột và chất béo (4/4/9 kcal mỗi gram). '
                'Dữ liệu còn thiếu hiển thị "–" và không được xem là 0.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _NutrientRow extends StatelessWidget {
  const _NutrientRow(
    this.label,
    this.amount, {
    this.indent = false,
    this.boldLabel = false,
    this.showDivider = true,
    this.compact = false,
  });

  final String label, amount;
  final bool indent;
  final bool boldLabel;
  final bool showDivider;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.only(
            left: indent ? 14 : 0,
            top: compact ? 8 : 13,
            bottom: compact ? 8 : 13,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: boldLabel ? FontWeight.w600 : FontWeight.w400,
                    color: indent
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Text(
                amount,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: boldLabel ? FontWeight.w700 : FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
          ),
      ],
    );
  }
}
