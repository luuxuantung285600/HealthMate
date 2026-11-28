import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_feature_visuals.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/information_button.dart';
import '../../../nutrition/models/nutrition_models.dart';
import '../../../nutrition_targets/models/nutrition_target.dart';
import '../../models/calorie_ring_data.dart';
import 'calorie_macro_ring.dart';

/// A short reading of the selected day's recorded energy, not a health score.
class MfpCaloriesCard extends StatelessWidget {
  const MfpCaloriesCard({
    required this.consumed,
    this.target,
    this.nutritionTarget,
    this.dayBadgeLabel,
    this.onEditTarget,
    this.targetStatus,
    this.editKey,
    this.budgetNote,
    this.onPersonalize,
    this.macros,
    this.nutritionTotals,
    this.exerciseCalories,
    this.exerciseMinutes,
    this.exerciseCaloriesPartial = false,
    this.budgetAdjustmentKcal = 0,
    this.onViewReport,
    this.onViewActivity,
    this.onViewMeals,
    super.key,
  });

  final double? consumed, target;
  final NutritionTarget? nutritionTarget;
  final String? dayBadgeLabel;
  final VoidCallback? onEditTarget, onPersonalize;
  final String? targetStatus, budgetNote;
  final Key? editKey;
  final Widget? macros;
  final NutritionTotals? nutritionTotals;
  final double? exerciseCalories;
  final int? exerciseMinutes;
  final bool exerciseCaloriesPartial;
  final double budgetAdjustmentKcal;
  final VoidCallback? onViewReport, onViewActivity, onViewMeals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final number = NumberFormat('#,##0', 'vi');
    final gramFormat = NumberFormat('0.#', 'vi');
    final validTarget = target != null && target!.isFinite && target! > 0;
    final remaining = validTarget && consumed != null
        ? target! - consumed!
        : null;
    final ring = CalorieRingData(
      consumed: consumed,
      target: target,
      totals: nutritionTotals,
    );

    final macroRows = [
      (
        label: 'Đạm',
        value: nutritionTotals?.proteinKnown == true
            ? nutritionTotals?.proteinG
            : null,
        goal: nutritionTarget?.proteinGTarget,
        color: HomeMacroColors.protein,
      ),
      (
        label: 'Tinh bột',
        value: nutritionTotals?.carbsKnown == true
            ? nutritionTotals?.carbsG
            : null,
        goal: nutritionTarget?.carbsGTarget,
        color: HomeMacroColors.carbs,
      ),
      (
        label: 'Chất béo',
        value: nutritionTotals?.fatKnown == true ? nutritionTotals?.fatG : null,
        goal: nutritionTarget?.fatGTarget,
        color: HomeMacroColors.fat,
      ),
    ];

    final isDark = theme.brightness == Brightness.dark;
    return AppCard(
      color: isDark ? const Color(0xFF16181F) : Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      'Mục tiêu calo',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  const InformationButton(
                    title: 'Cách đọc vòng calo',
                    message:
                        'Độ dài phần đã tô thể hiện calo đã nạp so với mục tiêu; phần xám là phần còn lại. Ba màu chia phần đã tô theo tỷ lệ năng lượng từ tinh bột, đạm và chất béo (4/4/9 kcal/g). Khi thiếu dữ liệu dưỡng chất, tiến độ dùng màu trung tính và không suy đoán tỷ lệ.',
                  ),
                ],
              ),
              if (onViewReport != null)
                TextButton(
                  key: const ValueKey('home-view-report'),
                  onPressed: onViewReport,
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.onSurface,
                    backgroundColor: scheme.surface,
                    side: BorderSide(color: scheme.outlineVariant),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    minimumSize: const Size(48, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: const Text('Xem báo cáo'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(1);
              final stacked = scale > 1.3 || constraints.maxWidth < 290;
              final ringDiameter = stacked
                  ? (176 * scale)
                        .clamp(170.0, constraints.maxWidth.clamp(170, 260))
                        .toDouble()
                  : math.min(176.0, constraints.maxWidth * 0.54);

              final ringWidget = Semantics(
                label:
                    '${consumed == null ? 'Chưa có số liệu' : '${number.format(consumed)} kcal đã nạp'}${validTarget ? ', mục tiêu ${number.format(target)} kcal' : ''}. '
                    '${ring.hasProgress ? 'Đã nạp ${number.format(ring.progress * 100)} phần trăm mục tiêu.' : 'Chưa đủ dữ liệu để tính tiến độ mục tiêu.'} '
                    '${ring.hasComposition ? 'Tỷ lệ năng lượng dưỡng chất: đạm ${number.format(ring.shares[0] * 100)} phần trăm, tinh bột ${number.format(ring.shares[1] * 100)} phần trăm, chất béo ${number.format(ring.shares[2] * 100)} phần trăm.' : 'Chưa có đủ dữ liệu để chia màu dưỡng chất.'}',
                child: SizedBox.square(
                  dimension: ringDiameter,
                  child: CalorieMacroRing(
                    key: const ValueKey('home-calorie-ring'),
                    data: ring,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: HomeMacroColors.badge,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              dayBadgeLabel ?? 'Hôm nay',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  AppIcons.flameFill,
                                  size: 22,
                                  color: HomeMacroColors.carbs,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  consumed == null
                                      ? '—'
                                      : number.format(consumed),
                                  key: const ValueKey('today-recorded-energy'),
                                  style: theme.textTheme.headlineMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: scheme.onSurface,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              validTarget
                                  ? '${number.format(target)} kcal'
                                  : targetStatus == null
                                  ? 'Chưa đặt mục tiêu'
                                  : 'kcal đã nạp',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );

              final macroColumn = Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < macroRows.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    _SegmentedMacroRow(
                      label: macroRows[i].label,
                      value: macroRows[i].value,
                      goal: macroRows[i].goal,
                      color: macroRows[i].color,
                      format: gramFormat,
                    ),
                  ],
                ],
              );

              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: ringWidget),
                    const SizedBox(height: 16),
                    macroColumn,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ringWidget,
                  const SizedBox(width: 16),
                  Expanded(child: macroColumn),
                ],
              );
            },
          ),
          if (consumed != null && consumed! > 0 && !ring.hasComposition)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Chưa đủ dữ liệu dưỡng chất để chia màu.',
                key: const ValueKey('home-calorie-macros-unavailable'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          if (targetStatus != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(targetStatus!, textAlign: TextAlign.center),
            ),
          if (onPersonalize != null)
            Center(
              child: TextButton(
                key: const ValueKey('open-personal-nutrition'),
                onPressed: onPersonalize,
                child: const Text('Thiết lập mục tiêu'),
              ),
            ),
          const Divider(height: 24),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.4;
              final columns = [
                _EnergyStat(
                  key: editKey,
                  value: validTarget ? number.format(target) : '—',
                  label: 'Mục tiêu',
                  icon: AppIcons.targetFill,
                  color: HomeMacroColors.badge,
                  semanticLabel: validTarget
                      ? 'Mục tiêu ${number.format(target)} kcal'
                      : 'Mục tiêu dinh dưỡng chưa được tải hoặc thiết lập',
                  onTap: onEditTarget,
                ),
                _EnergyStat(
                  valueKey: const ValueKey('today-remaining-energy'),
                  value: remaining == null
                      ? '—'
                      : number.format(remaining.abs()),
                  label: remaining != null && remaining < 0
                      ? 'Calo vượt mục tiêu'
                      : 'Calo còn lại',
                  icon: AppIcons.flameFill,
                  color: remaining != null && remaining < 0
                      ? HomeMacroColors.carbs
                      : HomeMacroColors.protein,
                  semanticLabel: remaining == null
                      ? 'Chưa có số liệu calo còn lại'
                      : '${number.format(remaining.abs())} kcal ${remaining >= 0 ? 'còn lại' : 'vượt mục tiêu'}',
                  onTap: onViewMeals,
                ),
                _EnergyStat(
                  valueKey: const ValueKey('home-exercise-energy'),
                  value: exerciseCalories != null
                      ? '${exerciseCaloriesPartial ? '≥ ' : ''}${number.format(exerciseCalories)}'
                      : exerciseMinutes != null
                      ? '${number.format(exerciseMinutes)} phút'
                      : '—',
                  label: 'Tập luyện',
                  icon: AppIcons.barbellFill,
                  color: AppFeatureVisual.workout.foreground(theme.brightness),
                  semanticLabel: exerciseCalories != null
                      ? 'Tập luyện ${exerciseCaloriesPartial ? 'ít nhất ' : ''}${number.format(exerciseCalories)} kcal vận động thêm ước tính'
                      : exerciseMinutes != null
                      ? 'Tập luyện ${number.format(exerciseMinutes)} phút đã ghi'
                      : 'Chưa tải được dữ liệu tập luyện',
                  onTap: onViewActivity,
                ),
              ];
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final stat in columns)
                    SizedBox(
                      width: stacked
                          ? constraints.maxWidth
                          : (constraints.maxWidth - 16) / 3,
                      child: stat,
                    ),
                ],
              );
            },
          ),
          if (exerciseCalories != null && exerciseCalories! > 0)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Calo vận động thêm là ước tính. Chỉ cộng vào calo còn lại khi bạn xác nhận ngoài mức thường ngày.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          if (exerciseCaloriesPartial)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Một số hoạt động chỉ có số phút. Calo tập đang hiển thị phần đã có ước tính.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          if (consumed != null &&
              validTarget &&
              budgetAdjustmentKcal > 0 &&
              budgetAdjustmentKcal.isFinite)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Nạp ròng: ${number.format(consumed)} − ${number.format(budgetAdjustmentKcal)} = ${number.format(consumed! - budgetAdjustmentKcal)} kcal. Mục tiêu gốc: ${number.format(target! - budgetAdjustmentKcal)} kcal.',
                key: const ValueKey('home-net-energy'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          if (budgetNote != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                budgetNote!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          if (macros != null) ...[const Divider(height: 20), macros!],
        ],
      ),
    );
  }
}

class _SegmentedMacroRow extends StatelessWidget {
  const _SegmentedMacroRow({
    required this.label,
    required this.value,
    required this.goal,
    required this.color,
    required this.format,
  });

  final String label;
  final double? value;
  final double? goal;
  final Color color;
  final NumberFormat format;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final ratio = value != null && goal != null && goal! > 0
        ? (value! / goal!).clamp(0.0, 1.0)
        : (value != null && value! > 0 ? 0.35 : 0.0);
    final valueText = value == null
        ? (goal != null && goal! > 0 ? '—/${format.format(goal)}g' : '—')
        : goal != null && goal! > 0
        ? '${format.format(value)}/${format.format(goal)}g'
        : '${format.format(value)} g';

    return Row(
      children: [
        _VerticalTickBar(
          ratio: ratio,
          activeColor: color,
          inactiveColor: isDark
              ? const Color(0xFF2B2F3A)
              : const Color(0xFFECEEF4),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(text: valueText),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 1),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _VerticalTickBar extends StatelessWidget {
  const _VerticalTickBar({
    required this.ratio,
    required this.activeColor,
    required this.inactiveColor,
  });

  final double ratio;
  final Color activeColor;
  final Color inactiveColor;

  @override
  Widget build(BuildContext context) {
    const totalTicks = 9;
    final filledTicks = (ratio * totalTicks).round().clamp(0, totalTicks);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = totalTicks - 1; i >= 0; i--)
          Container(
            width: 14,
            height: 2.6,
            margin: const EdgeInsets.symmetric(vertical: 1.1),
            decoration: BoxDecoration(
              color: i < filledTicks ? activeColor : inactiveColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }
}

class _EnergyStat extends StatelessWidget {
  const _EnergyStat({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
    required this.semanticLabel,
    this.valueKey,
    this.onTap,
    super.key,
  });

  final String value, label, semanticLabel;
  final IconData icon;
  final Color color;
  final Key? valueKey;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Column(
            children: [
              Text(
                value,
                key: valueKey,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 15, color: color),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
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
    );
  }
}
