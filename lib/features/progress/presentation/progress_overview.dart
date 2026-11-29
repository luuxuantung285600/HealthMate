import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_feature_visuals.dart';
import '../../../core/theme/app_icons.dart';
import '../../journal/presentation/journal_nutrition_overview.dart';
import '../../profile/models/body_metric.dart';
import '../../weekly_reflection/models/weekly_reflection.dart';

typedef TrendPoint = ({DateTime date, double? value});

Color _mfpCardBg(ThemeData theme) => theme.brightness == Brightness.dark
    ? const Color(0xFF1C1C28)
    : Colors.white;

Color _mfpCardBorder(ThemeData theme) => theme.brightness == Brightness.dark
    ? Colors.white.withValues(alpha: 0.06)
    : Colors.black.withValues(alpha: 0.06);

Color _mfpBarTrack(ThemeData theme) => theme.brightness == Brightness.dark
    ? const Color(0xFF12121B)
    : const Color(0xFFEEF0F6);

/// An absent observation stays distinct from an explicitly recorded zero.
class ProgressOverview extends StatelessWidget {
  const ProgressOverview({
    required this.reflection,
    required this.tab,
    this.controls,
    this.confirmedDays,
    this.onOpenTab,
    this.onOpenWeight,
    this.onManageGoals,
    this.onOpenWeeklyDigest,
    super.key,
  });
  final WeeklyReflection reflection;
  final int tab;
  final Widget? controls;
  final int? confirmedDays;
  final ValueChanged<int>? onOpenTab;
  final VoidCallback? onOpenWeight;
  final VoidCallback? onManageGoals;
  final VoidCallback? onOpenWeeklyDigest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;

    Widget trend(
      String title,
      String unit,
      Color color,
      IconData icon,
      double? Function(DayReflection) get,
      String id,
    ) => RecordedTrendCard(
      key: ValueKey('progress-trend-$id'),
      title: title,
      unit: unit,
      color: color,
      icon: icon,
      points: [
        for (final day in reflection.days)
          (date: day.date, value: day.isFuture ? null : get(day)),
      ],
    );

    if (tab == 0) {
      final kcalValues = [
        for (final day in reflection.days)
          day.isFuture || day.mealCount == 0 ? null : day.nutrition.kcal,
      ];
      final carbsValues = [
        for (final day in reflection.days)
          day.isFuture || day.mealCount == 0 || !day.nutrition.carbsKnown
              ? null
              : day.nutrition.carbsG,
      ];
      final fatValues = [
        for (final day in reflection.days)
          day.isFuture || day.mealCount == 0 || !day.nutrition.fatKnown
              ? null
              : day.nutrition.fatG,
      ];
      final proteinValues = [
        for (final day in reflection.days)
          day.isFuture || day.mealCount == 0 || !day.nutrition.proteinKnown
              ? null
              : day.nutrition.proteinG,
      ];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?controls,
          // 1. Calories 7-day capsule bar card (Image 4)
          _MfpCaloriesOverviewCard(
            values: kcalValues,
            color: JournalMacroColors.energy(brightness),
            onTap: onOpenTab == null ? null : () => onOpenTab!(1),
          ),
          const SizedBox(height: 14),
          // 2. Weight 2-column summary + minimalist green line chart (Image 4)
          _MfpWeightOverviewCard(
            reflection: reflection,
            onTap: onOpenWeight,
          ),
          const SizedBox(height: 14),
          // 3. Macros 3-row 7-day capsule bar card (Images 5 & 6)
          _MfpMacrosOverviewCard(
            carbsValues: carbsValues,
            fatValues: fatValues,
            proteinValues: proteinValues,
            onTap: onOpenTab == null ? null : () => onOpenTab!(3),
          ),
          if (onManageGoals != null) ...[
            const SizedBox(height: 16),
            Center(
              child: TextButton(
                key: const ValueKey('progress-manage-goals'),
                onPressed: onManageGoals,
                child: Text(
                  'Quản lý mục tiêu',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: brightness == Brightness.dark
                        ? const Color(0xFF60A5FA)
                        : const Color(0xFF2563EB),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
          if (onOpenWeeklyDigest != null) ...[
            const SizedBox(height: 8),
            _MfpReportsCard(onOpenWeeklyDigest: onOpenWeeklyDigest!),
          ],
          const SizedBox(height: 14),
        ],
      );
    }

    final cards = <Widget>[
      if (tab == 1)
        trend(
          'Năng lượng',
          'kcal',
          JournalMacroColors.energy(brightness),
          AppIcons.flameFill,
          (day) => day.mealCount > 0 ? day.nutrition.kcal : null,
          'kcal',
        ),
      if (tab == 3) ...[
        trend(
          'Tinh bột',
          'g',
          JournalMacroColors.carbs(brightness),
          AppIcons.wheatFill,
          (d) => d.mealCount > 0 && d.nutrition.carbsKnown
              ? d.nutrition.carbsG
              : null,
          'carbs',
        ),
        trend(
          'Chất đạm',
          'g',
          JournalMacroColors.protein(brightness),
          AppIcons.zapFill,
          (d) => d.mealCount > 0 && d.nutrition.proteinKnown
              ? d.nutrition.proteinG
              : null,
          'protein',
        ),
        trend(
          'Chất béo',
          'g',
          JournalMacroColors.fat(brightness),
          AppIcons.dropFill,
          (d) =>
              d.mealCount > 0 && d.nutrition.fatKnown ? d.nutrition.fatG : null,
          'fat',
        ),
        trend(
          'Chất xơ',
          'g',
          JournalMacroColors.fiber(brightness),
          AppIcons.leaf,
          (d) => d.mealCount > 0 && d.nutrition.fiberKnown
              ? d.nutrition.fiberG
              : null,
          'fiber',
        ),
      ],
      if (tab == 2) ...[
        trend(
          'Nước',
          'ml',
          AppFeatureVisual.water.foreground(brightness),
          AppIcons.dropFill,
          (d) => d.waterCount > 0 ? d.waterMl.toDouble() : null,
          'water',
        ),
        trend(
          'Vận động',
          'phút',
          AppFeatureVisual.activity.foreground(brightness),
          AppIcons.barbellFill,
          (d) => d.activityCount > 0 ? d.activityMinutes.toDouble() : null,
          'activity',
        ),
      ],
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?controls,
        for (final card in cards) ...[card, const SizedBox(height: 14)],
      ],
    );
  }
}

class _MfpCaloriesOverviewCard extends StatelessWidget {
  const _MfpCaloriesOverviewCard({
    required this.values,
    required this.color,
    this.onTap,
  });

  final List<double?> values;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recorded = values.whereType<double>().toList();
    final avg = recorded.isEmpty
        ? 0.0
        : recorded.fold(0.0, (a, b) => a + b) / recorded.length;
    final number = NumberFormat('#,##0', 'vi');

    return Material(
      key: const ValueKey('progress-trend-kcal'),
      color: _mfpCardBg(theme),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: _mfpCardBorder(theme)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Calo',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 19,
                      ),
                    ),
                  ),
                  Icon(
                    AppIcons.chevronRight,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  SizedBox(
                    width: 112,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TB 7 ngày',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            recorded.isEmpty
                                ? '—'
                                : '${number.format(avg)} kcal',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: recorded.isEmpty
                                  ? theme.colorScheme.onSurfaceVariant
                                  : null,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SevenDayCapsuleBars(
                      values: values,
                      fillColor: color,
                      barHeight: 96,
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

class _MfpWeightOverviewCard extends StatelessWidget {
  const _MfpWeightOverviewCard({required this.reflection, this.onTap});
  final WeeklyReflection reflection;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final lineColor = isDark
        ? const Color(0xFF4ADE80)
        : const Color(0xFF16A34A);
    final metrics = reflection.metrics;
    final numFmt = NumberFormat('0.#', 'vi');
    final dateFmt = DateFormat('d/M');

    return Material(
      key: const ValueKey('progress-weight-overview'),
      color: _mfpCardBg(theme),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: _mfpCardBorder(theme)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Cân nặng',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 19,
                      ),
                    ),
                  ),
                  Icon(
                    AppIcons.chevronRight,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (metrics.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Chưa có lần cân trong tuần này.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 118,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _MfpStatItem(
                            label: 'Đầu kỳ',
                            value: '${numFmt.format(metrics.first.weightKg)} kg',
                          ),
                          const SizedBox(height: 12),
                          _MfpStatItem(
                            label:
                                'Hiện tại (${dateFmt.format(metrics.last.measuredAt)})',
                            value: '${numFmt.format(metrics.last.weightKg)} kg',
                          ),
                          const SizedBox(height: 12),
                          _MfpStatItem(
                            label: 'Thay đổi',
                            value:
                                '${(reflection.weightChange ?? 0) > 0 ? '+' : ''}${numFmt.format(reflection.weightChange ?? 0)} kg',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 132,
                        child: _MfpMiniWeightChart(
                          metrics: metrics,
                          lineColor: lineColor,
                          cardBg: _mfpCardBg(theme),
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

class _MfpStatItem extends StatelessWidget {
  const _MfpStatItem({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _MfpMiniWeightChart extends StatelessWidget {
  const _MfpMiniWeightChart({
    required this.metrics,
    required this.lineColor,
    required this.cardBg,
  });

  final List<BodyMetric> metrics;
  final Color lineColor;
  final Color cardBg;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weights = metrics.map((m) => m.weightKg).toList();
    final minW = weights.reduce(math.min);
    final maxW = weights.reduce(math.max);
    final pad = math.max(1.5, (maxW - minW) * 0.5);
    final rawMinY = (minW - pad).floorToDouble();
    final rawMaxY = (maxW + pad).ceilToDouble();
    final interval = math.max(1.0, ((rawMaxY - rawMinY) / 3).ceilToDouble());
    final minY = rawMinY;
    final maxY = minY + (((rawMaxY - minY) / interval).ceil() * interval);
    final dateFmt = DateFormat('d/M');

    final spots = [
      if (metrics.length == 1) ...[
        FlSpot(0, metrics.first.weightKg),
        FlSpot(1, metrics.first.weightKg),
      ] else
        for (var i = 0; i < metrics.length; i++)
          FlSpot(i.toDouble(), metrics[i].weightKg),
    ];

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: math.max(1, spots.length - 1).toDouble(),
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: interval,
          getDrawingHorizontalLine: (_) => FlLine(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: interval,
              reservedSize: 38,
              getTitlesWidget: (value, meta) {
                final diff = ((value - minY) / interval).round() * interval -
                    (value - minY);
                if (diff.abs() > 0.05) return const SizedBox.shrink();
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    value.toStringAsFixed(0),
                    maxLines: 1,
                    softWrap: false,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: math.max(1, spots.length - 1).toDouble(),
              reservedSize: 24,
              getTitlesWidget: (value, meta) {
                if ((value - value.roundToDouble()).abs() > 0.01) {
                  return const SizedBox.shrink();
                }
                final idx = value.round();
                if (idx == 0) {
                  return SideTitleWidget(
                    meta: meta,
                    child: Text(
                      dateFmt.format(metrics.first.measuredAt),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  );
                }
                if (idx == spots.length - 1 && metrics.length > 1) {
                  return SideTitleWidget(
                    meta: meta,
                    child: Text(
                      dateFmt.format(metrics.last.measuredAt),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            color: lineColor,
            barWidth: 2.8,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: true,
              getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                radius: 4.2,
                color: cardBg,
                strokeWidth: 2.6,
                strokeColor: lineColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MfpMacrosOverviewCard extends StatelessWidget {
  const _MfpMacrosOverviewCard({
    required this.carbsValues,
    required this.fatValues,
    required this.proteinValues,
    this.onTap,
  });

  final List<double?> carbsValues;
  final List<double?> fatValues;
  final List<double?> proteinValues;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;

    return Material(
      color: _mfpCardBg(theme),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: _mfpCardBorder(theme)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Đa lượng',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 19,
                      ),
                    ),
                  ),
                  Icon(
                    AppIcons.chevronRight,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _MfpMacroBarSection(
                label: 'Tinh bột',
                icon: AppIcons.wheatFill,
                color: JournalMacroColors.carbs(brightness),
                values: carbsValues,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Divider(
                  height: 1,
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.35,
                  ),
                ),
              ),
              _MfpMacroBarSection(
                label: 'Chất béo',
                icon: AppIcons.dropFill,
                color: JournalMacroColors.fat(brightness),
                values: fatValues,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Divider(
                  height: 1,
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.35,
                  ),
                ),
              ),
              _MfpMacroBarSection(
                label: 'Chất đạm',
                icon: AppIcons.zapFill,
                color: JournalMacroColors.protein(brightness),
                values: proteinValues,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MfpMacroBarSection extends StatelessWidget {
  const _MfpMacroBarSection({
    required this.label,
    required this.icon,
    required this.color,
    required this.values,
  });

  final String label;
  final IconData icon;
  final Color color;
  final List<double?> values;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recorded = values.whereType<double>().toList();
    final avg = recorded.isEmpty
        ? 0.0
        : recorded.fold(0.0, (a, b) => a + b) / recorded.length;
    final number = NumberFormat('0.#', 'vi');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SizedBox(
          width: 112,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 15, color: color),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'TB 7 ngày',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  recorded.isEmpty ? '—' : '${number.format(avg)}g',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: recorded.isEmpty
                        ? theme.colorScheme.onSurfaceVariant
                        : null,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SevenDayCapsuleBars(
            values: values,
            fillColor: color,
            barHeight: 92,
          ),
        ),
      ],
    );
  }
}

class _SevenDayCapsuleBars extends StatelessWidget {
  const _SevenDayCapsuleBars({
    required this.values,
    required this.fillColor,
    required this.barHeight,
  });

  final List<double?> values;
  final Color fillColor;
  final double barHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const labels = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    final maxVal = values.whereType<double>().fold(0.0, math.max);
    final trackColor = _mfpBarTrack(theme);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 14,
                  height: barHeight,
                  decoration: BoxDecoration(
                    color: trackColor,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  alignment: Alignment.bottomCenter,
                  clipBehavior: Clip.antiAlias,
                  child: i < values.length && values[i] != null && maxVal > 0
                      ? FractionallySizedBox(
                          heightFactor: (values[i]! / maxVal).clamp(0.08, 1.0),
                          widthFactor: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: fillColor,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(height: 8),
                Text(
                  labels[i],
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MfpReportsCard extends StatelessWidget {
  const _MfpReportsCard({required this.onOpenWeeklyDigest});
  final VoidCallback onOpenWeeklyDigest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: _mfpCardBg(theme),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: _mfpCardBorder(theme)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenWeeklyDigest,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Báo cáo',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 19,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tóm tắt tuần',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Icon(
                    AppIcons.chevronRight,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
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

class RecordedTrendCard extends StatelessWidget {
  const RecordedTrendCard({
    required this.title,
    required this.unit,
    required this.color,
    required this.points,
    this.icon,
    this.controls,
    this.referenceHero = false,
    super.key,
  });
  final String title, unit;
  final Color color;
  final IconData? icon;
  final List<TrendPoint> points;
  final Widget? controls;
  final bool referenceHero;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final recorded = points.where((point) => point.value != null).toList();
    final average = recorded.isEmpty
        ? null
        : recorded.fold(0.0, (sum, point) => sum + point.value!) /
              recorded.length;
    final largest = recorded.fold(
      1.0,
      (max, point) => math.max(max, point.value!),
    );
    final roughStep = largest / 3;
    final magnitude = math
        .pow(10, (math.log(roughStep) / math.ln10).floor())
        .toDouble();
    final step =
        [1.0, 2.0, 5.0, 10.0].firstWhere((n) => n * magnitude >= roughStep) *
        magnitude;
    final maximum = (largest / step).ceil() * step;
    final number = NumberFormat('#,##0.#', 'vi');
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final cardIcon = icon ?? AppIcons.chartNoAxesCombined;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _mfpCardBg(theme),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _mfpCardBorder(theme)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: isDark ? 0.16 : 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(cardIcon, size: 19, color: color),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${recorded.length} / ${points.length} ngày có dữ liệu',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: color.withValues(alpha: isDark ? 0.12 : 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              average == null
                  ? 'Chưa có dữ liệu đã ghi'
                  : '${number.format(average)} $unit / ngày có dữ liệu',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: average == null
                    ? theme.colorScheme.onSurfaceVariant
                    : color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (controls != null) ...[
            const SizedBox(height: 12),
            controls!,
          ],
          if (recorded.isNotEmpty) ...[
            const SizedBox(height: 16),
            Semantics(
              label:
                  '$title, đơn vị $unit. ${points.map((p) => '${DateFormat('dd/MM').format(p.date)}: ${p.value == null ? 'chưa ghi' : '${number.format(p.value)} $unit'}').join('. ')}',
              child: ExcludeSemantics(
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: math.max(constraints.maxWidth, 280 * scale),
                      height: 170 + MediaQuery.textScalerOf(context).scale(26),
                      child: LineChart(
                        key: title == 'Năng lượng'
                            ? const ValueKey('weekly-chart')
                            : null,
                        LineChartData(
                          minX: 0,
                          maxX: math.max(1, points.length - 1).toDouble(),
                          minY: 0,
                          maxY: maximum,
                          gridData: FlGridData(
                            drawVerticalLine: false,
                            horizontalInterval: step,
                            getDrawingHorizontalLine: (_) => FlLine(
                              color: theme.colorScheme.outlineVariant
                                  .withValues(alpha: isDark ? 0.25 : 0.45),
                              strokeWidth: 1,
                              dashArray: const [4, 4],
                            ),
                          ),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                interval: step,
                                reservedSize: 40 * scale,
                                getTitlesWidget: (value, meta) =>
                                    SideTitleWidget(
                                      meta: meta,
                                      child: Text(
                                        NumberFormat.compact(
                                          locale: 'vi',
                                        ).format(value),
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                              ),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                interval: points.length > 4 ? 2 : 1,
                                reservedSize:
                                    MediaQuery.textScalerOf(context).scale(22) +
                                    10,
                                getTitlesWidget: (value, meta) {
                                  final index = value.toInt();
                                  if (index < 0 ||
                                      index >= points.length ||
                                      value != index.toDouble()) {
                                    return const SizedBox.shrink();
                                  }
                                  return SideTitleWidget(
                                    meta: meta,
                                    child: Text(
                                      DateFormat(
                                        'd/M',
                                      ).format(points[index].date),
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          lineTouchData: LineTouchData(
                            touchTooltipData: LineTouchTooltipData(
                              fitInsideHorizontally: true,
                              fitInsideVertically: true,
                              tooltipBorderRadius: BorderRadius.circular(12),
                              getTooltipColor: (_) => isDark
                                  ? const Color(0xFF28263C)
                                  : const Color(0xFF18181B),
                              getTooltipItems: (spots) => spots.map((spot) {
                                final point = points[spot.x.round()];
                                return LineTooltipItem(
                                  '${DateFormat('dd/MM').format(point.date)}\n${number.format(point.value)} $unit',
                                  const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          lineBarsData: [
                            LineChartBarData(
                              spots: [
                                for (final entry in points.indexed)
                                  entry.$2.value == null
                                      ? FlSpot.nullSpot
                                      : FlSpot(
                                          entry.$1.toDouble(),
                                          entry.$2.value!,
                                        ),
                              ],
                              color: color,
                              barWidth: 3,
                              isStrokeCapRound: true,
                              isCurved: true,
                              curveSmoothness: 0.28,
                              preventCurveOverShooting: true,
                              belowBarData: BarAreaData(
                                show: true,
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    color.withValues(
                                      alpha: isDark ? 0.28 : 0.20,
                                    ),
                                    color.withValues(alpha: 0.0),
                                  ],
                                ),
                              ),
                              dotData: FlDotData(
                                show: true,
                                getDotPainter: (spot, percent, bar, index) =>
                                    FlDotCirclePainter(
                                      radius: 4,
                                      color: color,
                                      strokeWidth: 2,
                                      strokeColor: _mfpCardBg(theme),
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: _mfpBarTrack(theme),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'Chưa có dữ liệu đã ghi trong tuần này',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
