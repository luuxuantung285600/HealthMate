import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/utils/local_date_key.dart';
import '../../../shared/providers/local_clock_provider.dart';
import '../../activity/models/activity_energy.dart';
import '../../activity/models/activity_log.dart';
import '../../activity/presentation/activity_log_dialog.dart';
import '../../activity/providers/activity_providers.dart';
import '../../auth/providers/auth_providers.dart';
import '../../food_library/presentation/food_nutrition_text.dart';
import '../../journal/presentation/journal_nutrition_overview.dart';
import '../../journal/presentation/wao_log_meal_screen.dart';
import '../../nutrition/models/extra_nutrients.dart';
import '../../nutrition/models/nutrition_models.dart';
import '../../nutrition/providers/nutrition_providers.dart';
import '../../nutrition_targets/models/nutrition_target.dart';
import '../../nutrition_targets/providers/nutrition_target_providers.dart';
import '../../weekly_reflection/models/weekly_reflection.dart';
import '../../weekly_reflection/providers/weekly_reflection_providers.dart';
import '../../wellness/models/wellness_models.dart';
import '../../wellness/presentation/health_connect_steps_card.dart';
import '../../wellness/providers/wellness_providers.dart';
import '../models/body_metric.dart';
import '../models/profile_validation.dart';
import '../providers/profile_providers.dart';
import 'body_metric_form_dialog.dart';
import 'delete_body_metric_dialog.dart';

// Neutral Light/Dark surfaces (no purple background, per user request).
Color _statsCanvasBg(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF0D0F14)
    : const Color(0xFFF5F6FA);

Color _statsCardBg(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF171A23)
    : Colors.white;

Color _statsSubBg(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF1F2330)
    : const Color(0xFFF0F2F7);

Color _statsBorder(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF262B3A)
    : const Color(0xFFE5E8F0);

const _dayLabels = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

// ============================================================================
// 1. BÁO CÁO DINH DƯỠNG (Ngày / Tuần)
// ============================================================================

class ProfileNutritionReportScreen extends ConsumerStatefulWidget {
  const ProfileNutritionReportScreen({super.key});

  @override
  ConsumerState<ProfileNutritionReportScreen> createState() =>
      _ProfileNutritionReportScreenState();
}

class _ProfileNutritionReportScreenState
    extends ConsumerState<ProfileNutritionReportScreen> {
  int _tab = 0; // 0 = Ngày, 1 = Tuần
  int _dayOffset = 0;
  int _weekOffset = 0;
  int _weekChartMode = 0; // 0 = Lượng tiêu thụ, 1 = Thặng dư
  int _macroTab = 0; // 0 = Đạm, 1 = Đường bột, 2 = Chất béo

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = JournalMacroColors.energy(theme.brightness);
    final today = localDateOnly(ref.watch(localClockProvider));
    final selectedDay = today.add(Duration(days: _dayOffset));
    final selectedWeekStart = weekStart(today).add(Duration(days: _weekOffset * 7));
    final selectedWeekEnd = selectedWeekStart.add(const Duration(days: 6));

    final dayKey = localDateKey(selectedDay);
    final dayMealsAsync = ref.watch(mealLogsProvider(selectedDay));
    final targetAsync = ref.watch(nutritionTargetProvider(dayKey));
    final weekLogsAsync = ref.watch(weeklyLogsProvider(selectedWeekStart));

    final target = targetAsync.value;
    final targetKcal = target?.kcalTarget ?? 2000.0;
    final targetProtein = target?.proteinGTarget ?? 100.0;
    final targetCarbs = target?.carbsGTarget ?? 250.0;
    final targetFat = target?.fatGTarget ?? 65.0;

    return Scaffold(
      backgroundColor: _statsCanvasBg(context),
      appBar: AppBar(
        backgroundColor: _statsCanvasBg(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Báo cáo dinh dưỡng',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
      ),
      body: Column(
        children: [
          // Underline tabs: Ngày | Tuần
          Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: _statsBorder(context))),
            ),
            child: Row(
              children: [
                for (final entry in const [(0, 'Ngày'), (1, 'Tuần')])
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _tab = entry.$1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: _tab == entry.$1
                                  ? accent
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                        ),
                        child: Text(
                          entry.$2,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: _tab == entry.$1
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: _tab == entry.$1
                                ? accent
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _tab == 0
                ? _buildDayTab(
                    context,
                    theme: theme,
                    isDark: isDark,
                    accent: accent,
                    selectedDay: selectedDay,
                    canGoNext: _dayOffset < 0,
                    meals: dayMealsAsync.value ?? const [],
                    target: target,
                    targetKcal: targetKcal,
                    targetProtein: targetProtein,
                    targetCarbs: targetCarbs,
                    targetFat: targetFat,
                  )
                : _buildWeekTab(
                    context,
                    theme: theme,
                    isDark: isDark,
                    accent: accent,
                    weekStartDate: selectedWeekStart,
                    weekEndDate: selectedWeekEnd,
                    today: today,
                    canGoNext: _weekOffset < 0,
                    logs: weekLogsAsync.value,
                    targetKcal: targetKcal,
                    targetProtein: targetProtein,
                    targetCarbs: targetCarbs,
                    targetFat: targetFat,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayTab(
    BuildContext context, {
    required ThemeData theme,
    required bool isDark,
    required Color accent,
    required DateTime selectedDay,
    required bool canGoNext,
    required List<MealLog> meals,
    required NutritionTarget? target,
    required double targetKcal,
    required double targetProtein,
    required double targetCarbs,
    required double targetFat,
  }) {
    final totals = sumNutritionTotals(meals.map((m) => m.totals));
    final kcalProgress = targetKcal > 0
        ? (totals.kcal / targetKcal).clamp(0.0, 1.0)
        : 0.0;
    final numFmt = NumberFormat('#,##0', 'vi');
    final decFmt = NumberFormat('0.#', 'vi');
    final b = theme.brightness;

    // Aggregate foods by contributor for selected macro
    final contributors = _aggregateContributors(meals, _macroTab);

    final totalMacroKcal =
        totals.proteinG * 4 + totals.carbsG * 4 + totals.fatG * 9;
    final pShare = totalMacroKcal > 0
        ? (totals.proteinG * 4 / totalMacroKcal * 100)
        : 0.0;
    final cShare = totalMacroKcal > 0
        ? (totals.carbsG * 4 / totalMacroKcal * 100)
        : 0.0;
    final fShare = totalMacroKcal > 0
        ? (totals.fatG * 9 / totalMacroKcal * 100)
        : 0.0;
    final targetMacroKcal =
        targetProtein * 4 + targetCarbs * 4 + targetFat * 9;
    final pTargetPct = targetMacroKcal > 0
        ? (targetProtein * 4 / targetMacroKcal * 100).round()
        : 20;
    final cTargetPct = targetMacroKcal > 0
        ? (targetCarbs * 4 / targetMacroKcal * 100).round()
        : 50;
    final fTargetPct = math.max(0, 100 - pTargetPct - cTargetPct);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        _DateSwitcherRow(
          label: DateFormat('dd/MM').format(selectedDay),
          onPrev: () => setState(() => _dayOffset--),
          onNext: canGoNext ? () => setState(() => _dayOffset++) : null,
        ),
        const SizedBox(height: 16),
        Text(
          'Lượng calo trong ngày',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        const SizedBox(height: 12),
        // Daily calories progress card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _statsCardBg(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _statsBorder(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Calo nạp vào',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: numFmt.format(totals.kcal.round()),
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              TextSpan(
                                text: ' / ${numFmt.format(targetKcal.round())} kcal',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    children: [
                      Text(
                        'Ghi món ăn',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        borderRadius: BorderRadius.circular(99),
                        onTap: () {
                          final now = DateTime.now();
                          Navigator.of(context, rootNavigator: true).push(
                            MaterialPageRoute<void>(
                              builder: (_) => WaoLogMealScreen(
                                initialTime: DateTime(
                                  selectedDay.year,
                                  selectedDay.month,
                                  selectedDay.day,
                                  now.hour,
                                  now.minute,
                                ),
                              ),
                            ),
                          );
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: isDark ? 0.2 : 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(AppIcons.plus, color: accent, size: 20),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: kcalProgress,
                  minHeight: 14,
                  color: accent,
                  backgroundColor: _statsSubBg(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Contextual insight card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _statsCardBg(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _statsBorder(context)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(AppIcons.sparklesFill, size: 18, color: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meals.isEmpty
                          ? 'Bạn chưa ghi bữa ăn nào trong ngày này'
                          : totals.kcal < targetKcal * 0.7
                          ? 'Bạn ơi! Có quên ghi bữa nào không?'
                          : totals.kcal > targetKcal * 1.15
                          ? 'Hôm nay năng lượng hơi vượt mục tiêu'
                          : 'Lượng nạp hôm nay rất cân đối!',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      meals.isEmpty
                          ? 'Hãy ghi lại bữa sáng, trưa hoặc tối để theo dõi chính xác năng lượng và vi chất.'
                          : totals.proteinG < targetProtein * 0.6
                          ? 'Hãy bổ sung thêm đạm (trứng, thịt nạc, cá, đậu) vào bữa tiếp theo để hỗ trợ cơ bắp tốt hơn.'
                          : 'Duy trì ghi nhận đều đặn giúp báo cáo tuần phản ánh chính xác tiến trình của bạn.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Tổng quan dinh dưỡng & đa lượng',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          decoration: BoxDecoration(
            color: _statsCardBg(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _statsBorder(context)),
          ),
          child: Row(
            children: [
              _MacroSummaryCol(
                icon: AppIcons.zapFill,
                color: JournalMacroColors.protein(b),
                label: 'CHẤT ĐẠM',
                grams: '${decFmt.format(totals.proteinG)} g',
                shareText: '${decFmt.format(pShare)} / $pTargetPct%',
              ),
              _MacroSummaryCol(
                icon: AppIcons.wheatFill,
                color: JournalMacroColors.carbs(b),
                label: 'ĐƯỜNG BỘT',
                grams: '${decFmt.format(totals.carbsG)} g',
                shareText: '${decFmt.format(cShare)} / $cTargetPct%',
              ),
              _MacroSummaryCol(
                icon: AppIcons.dropFill,
                color: JournalMacroColors.fat(b),
                label: 'CHẤT BÉO',
                grams: '${decFmt.format(totals.fatG)} g',
                shareText: '${decFmt.format(fShare)} / $fTargetPct%',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // "So sánh các chỉ số khác ⌄" button -> opens full nutrient comparison sheet
        InkWell(
          onTap: () => _showFullNutrientComparisonSheet(
            context,
            totals: totals,
            targetKcal: targetKcal,
            targetProtein: targetProtein,
            targetCarbs: targetCarbs,
            targetFat: targetFat,
          ),
          borderRadius: BorderRadius.circular(99),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: _statsSubBg(context),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'So sánh các chỉ số khác',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(AppIcons.chevronDown, size: 16, color: accent),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Thực phẩm đóng góp nhiều nhất',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        const SizedBox(height: 12),
        _MacroSelectorPills(
          selected: _macroTab,
          onSelect: (i) => setState(() => _macroTab = i),
        ),
        const SizedBox(height: 12),
        if (contributors.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _statsCardBg(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _statsBorder(context)),
            ),
            child: Text(
              'Chưa có thực phẩm nào trong ngày này.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: _statsCardBg(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _statsBorder(context)),
            ),
            child: Column(
              children: [
                for (var i = 0; i < math.min(6, contributors.length); i++) ...[
                  if (i > 0)
                    Divider(height: 1, color: _statsBorder(context)),
                  ListTile(
                    dense: true,
                    title: Text(
                      contributors[i].$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: Text(
                      '${decFmt.format(contributors[i].$2)} g',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildWeekTab(
    BuildContext context, {
    required ThemeData theme,
    required bool isDark,
    required Color accent,
    required DateTime weekStartDate,
    required DateTime weekEndDate,
    required DateTime today,
    required bool canGoNext,
    required WeekLogs? logs,
    required double targetKcal,
    required double targetProtein,
    required double targetCarbs,
    required double targetFat,
  }) {
    final reflection = summarizeWeek(
      weekStartDate,
      today,
      logs ??
          WeekLogs(
            meals: const [],
            water: const [],
            activities: const [],
            loadedAt: today,
          ),
    );
    final numFmt = NumberFormat('#,##0', 'vi');
    final decFmt = NumberFormat('0.#', 'vi');
    final b = theme.brightness;

    final weekKcalTarget = targetKcal * 7;
    final weekKcalActual = reflection.nutrition.kcal;
    final recordedDays = reflection.days.where((d) => d.mealCount > 0).length;
    final weekSurplus = recordedDays == 0
        ? 0.0
        : weekKcalActual - (targetKcal * recordedDays);

    final dayKcalValues = [
      for (final d in reflection.days) d.mealCount > 0 ? d.nutrition.kcal : 0.0,
    ];
    final daySurplusValues = [
      for (final d in reflection.days)
        d.mealCount > 0 ? d.nutrition.kcal - targetKcal : 0.0,
    ];

    // Macro quality section
    final macroColor = switch (_macroTab) {
      0 => JournalMacroColors.protein(b),
      1 => JournalMacroColors.carbs(b),
      _ => JournalMacroColors.fat(b),
    };
    final macroDailyTarget = switch (_macroTab) {
      0 => targetProtein,
      1 => targetCarbs,
      _ => targetFat,
    };
    final macroDayValues = [
      for (final d in reflection.days)
        d.mealCount > 0
            ? switch (_macroTab) {
                0 => d.nutrition.proteinG,
                1 => d.nutrition.carbsG,
                _ => d.nutrition.fatG,
              }
            : 0.0,
    ];
    final macroWeekTotal = macroDayValues.fold(0.0, (a, v) => a + v);
    final macroDaysHit = macroDayValues
        .where((v) => v >= macroDailyTarget * 0.9 && v > 0)
        .length;
    final weekContributors = _aggregateContributors(
      logs?.meals ?? const [],
      _macroTab,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        _DateSwitcherRow(
          label:
              '${DateFormat('dd/MM').format(weekStartDate)} – ${DateFormat('dd/MM').format(weekEndDate)}',
          onPrev: () => setState(() => _weekOffset--),
          onNext: canGoNext ? () => setState(() => _weekOffset++) : null,
        ),
        const SizedBox(height: 14),
        // Segmented toggle: Lượng tiêu thụ | Thặng dư
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: _statsSubBg(context),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Row(
            children: [
              for (final opt in const [(0, 'Lượng tiêu thụ'), (1, 'Thặng dư')])
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _weekChartMode = opt.$1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: _weekChartMode == opt.$1
                            ? _statsCardBg(context)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        opt.$2,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: _weekChartMode == opt.$1
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // 7-day bar chart
        Container(
          height: 210,
          padding: const EdgeInsets.fromLTRB(12, 18, 16, 12),
          decoration: BoxDecoration(
            color: _statsCardBg(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _statsBorder(context)),
          ),
          child: _WeeklyBarChart(
            values: _weekChartMode == 0 ? dayKcalValues : daySurplusValues,
            barColor: accent,
            negativeColor: const Color(0xFFEF4444),
            targetLine: _weekChartMode == 0 ? targetKcal : 0,
            allowNegative: _weekChartMode == 1,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _StatMiniCard(
                label: _weekChartMode == 0
                    ? 'Mục tiêu tuần'
                    : 'Mức duy trì (TDEE)',
                value:
                    '${numFmt.format((_weekChartMode == 0 ? weekKcalTarget : targetKcal).round())} kcal',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatMiniCard(
                label: _weekChartMode == 0
                    ? 'Đã nạp trong tuần'
                    : 'Thặng dư / tuần',
                value: _weekChartMode == 0
                    ? '${numFmt.format(weekKcalActual.round())} kcal'
                    : '${weekSurplus > 0 ? '+' : ''}${numFmt.format(weekSurplus.round())} kcal',
                valueColor: accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Text(
          'Tổng quan chất lượng dinh dưỡng',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        const SizedBox(height: 12),
        _MacroSelectorPills(
          selected: _macroTab,
          onSelect: (i) => setState(() => _macroTab = i),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatMiniCard(
                label: 'Đã nạp trong tuần',
                value:
                    '${numFmt.format(macroWeekTotal.round())} / ${numFmt.format((macroDailyTarget * 7).round())} g',
                valueColor: macroColor,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatMiniCard(
                label: 'Ngày đạt mục tiêu',
                value: '$macroDaysHit / 7 ngày',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          height: 185,
          padding: const EdgeInsets.fromLTRB(12, 16, 16, 12),
          decoration: BoxDecoration(
            color: _statsCardBg(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _statsBorder(context)),
          ),
          child: _WeeklyBarChart(
            values: macroDayValues,
            barColor: macroColor,
            targetLine: macroDailyTarget,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          switch (_macroTab) {
            0 => 'Nguồn đạm chính',
            1 => 'Nguồn đường bột chính',
            _ => 'Nguồn chất béo chính',
          },
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            fontSize: 16.5,
          ),
        ),
        const SizedBox(height: 10),
        if (weekContributors.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _statsCardBg(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _statsBorder(context)),
            ),
            child: Text(
              'Chưa có bữa ăn nào trong tuần này.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: _statsCardBg(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _statsBorder(context)),
            ),
            child: Column(
              children: [
                for (var i = 0; i < math.min(5, weekContributors.length); i++) ...[
                  if (i > 0)
                    Divider(height: 1, color: _statsBorder(context)),
                  ListTile(
                    dense: true,
                    title: Text(
                      weekContributors[i].$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: Text(
                      '${decFmt.format(weekContributors[i].$2)} g',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: macroColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  List<(String, double)> _aggregateContributors(
    List<MealLog> meals,
    int macroTab,
  ) {
    final map = <String, double>{};
    for (final meal in meals) {
      for (final item in meal.items) {
        final v = switch (macroTab) {
          0 => item.nutrition.proteinG,
          1 => item.nutrition.carbsG,
          _ => item.nutrition.fatG,
        };
        if (v > 0) {
          map[item.name] = (map[item.name] ?? 0) + v;
        }
      }
    }
    final list = map.entries.map((e) => (e.key, e.value)).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
    return list;
  }

  void _showFullNutrientComparisonSheet(
    BuildContext context, {
    required NutritionTotals totals,
    required double targetKcal,
    required double targetProtein,
    required double targetCarbs,
    required double targetFat,
  }) {
    final theme = Theme.of(context);
    final numFmt = NumberFormat('0.#', 'vi');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: _statsCardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.82,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              Row(
                children: [
                  const Expanded(flex: 5, child: SizedBox()),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Tổng',
                      textAlign: TextAlign.right,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      'Mục tiêu',
                      textAlign: TextAlign.right,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _CompareNutrientRow(
                'Năng lượng',
                foodNumber(totals.kcal),
                '${foodNumber(targetKcal)} kcal',
                bold: true,
              ),
              _CompareNutrientRow(
                'Đường bột (carb)',
                numFmt.format(totals.carbsG),
                '${numFmt.format(targetCarbs)} g',
                bold: true,
              ),
              _CompareNutrientRow(
                'Chất xơ',
                totals.fiberKnown ? numFmt.format(totals.fiberG) : '–',
                '30 g',
                indent: true,
              ),
              _CompareNutrientRow(
                'Chất béo (fat)',
                numFmt.format(totals.fatG),
                '${numFmt.format(targetFat)} g',
                bold: true,
              ),
              _CompareNutrientRow(
                'Chất đạm (protein)',
                numFmt.format(totals.proteinG),
                '${numFmt.format(targetProtein)} g',
                bold: true,
              ),
              _CompareNutrientRow(
                'Muối',
                totals.saltEquivalentG == null
                    ? '–'
                    : numFmt.format(totals.saltEquivalentG!),
                '5 g',
                bold: true,
              ),
              for (final group in const ['Vitamin', 'Khoáng chất']) ...[
                const SizedBox(height: 18),
                Text(
                  group,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                for (final n in ExtraNutrient.values.where(
                  (e) => e.group == group,
                ))
                  _CompareNutrientRow(
                    n.label,
                    (totals.extraNutrients[n.name] ?? 0) > 0
                        ? numFmt.format(totals.extraNutrients[n.name]!)
                        : '–',
                    n.unit,
                    indent: true,
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 2. THỐNG KÊ HOẠT ĐỘNG
// ============================================================================

class ProfileActivityStatsScreen extends ConsumerStatefulWidget {
  const ProfileActivityStatsScreen({super.key});

  @override
  ConsumerState<ProfileActivityStatsScreen> createState() =>
      _ProfileActivityStatsScreenState();
}

class _ProfileActivityStatsScreenState
    extends ConsumerState<ProfileActivityStatsScreen> {
  int _weekOffset = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final coral = const Color(0xFFEF5350);
    final today = localDateOnly(ref.watch(localClockProvider));
    final currentStart = weekStart(today).add(Duration(days: _weekOffset * 7));
    final prevStart = currentStart.subtract(const Duration(days: 7));
    final currentEnd = currentStart.add(const Duration(days: 6));

    final currentLogs = ref.watch(weeklyLogsProvider(currentStart)).value;
    final prevLogs = ref.watch(weeklyLogsProvider(prevStart)).value;

    double activityKcal(ActivityLog a) {
      final e = a.energyEstimate;
      if (e != null) {
        final met = activityMetForCode(e.metCode)?.met;
        if (met != null) {
          return met * e.weightKg * (e.durationSeconds / 3600.0);
        }
      }
      return a.durationMinutes * 5.0;
    }

    final dayKcal = List<double>.filled(7, 0);
    for (final a in currentLogs?.activities ?? const <ActivityLog>[]) {
      final idx = a.performedAt.weekday - 1;
      if (idx >= 0 && idx < 7) dayKcal[idx] += activityKcal(a);
    }
    final thisWeekKcal = dayKcal.fold(0.0, (a, b) => a + b);
    final lastWeekKcal = (prevLogs?.activities ?? const <ActivityLog>[])
        .fold(0.0, (a, b) => a + activityKcal(b));
    final thisWeekMinutes = (currentLogs?.activities ?? const <ActivityLog>[])
        .fold(0, (a, b) => a + b.durationMinutes);
    const weeklyGoalKcal = 800.0;
    final numFmt = NumberFormat('#,##0', 'vi');

    return Scaffold(
      backgroundColor: _statsCanvasBg(context),
      appBar: AppBar(
        backgroundColor: _statsCanvasBg(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Thống kê hoạt động',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: 'Ghi hoạt động',
            icon: const Icon(AppIcons.plus),
            onPressed: () async {
              final draft = await showDialog<ActivityLogDraft>(
                context: context,
                builder: (_) => ActivityLogDialog(selectedDate: today),
              );
              if (draft == null || !context.mounted) return;
              await ref.read(activityControllerProvider.notifier).add(draft);
              ref.invalidate(weeklyLogsProvider(currentStart));
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _DateSwitcherRow(
            label:
                '${DateFormat('dd/MM').format(currentStart)} – ${DateFormat('dd/MM').format(currentEnd)}',
            onPrev: () => setState(() => _weekOffset--),
            onNext: _weekOffset < 0
                ? () => setState(() => _weekOffset++)
                : null,
          ),
          const SizedBox(height: 14),
          Container(
            height: 200,
            padding: const EdgeInsets.fromLTRB(12, 18, 16, 12),
            decoration: BoxDecoration(
              color: _statsCardBg(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _statsBorder(context)),
            ),
            child: _WeeklyBarChart(
              values: dayKcal,
              barColor: coral,
              targetLine: weeklyGoalKcal / 7,
            ),
          ),
          const SizedBox(height: 16),
          // Thống kê calo tập luyện card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _statsCardBg(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _statsBorder(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: coral.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(AppIcons.flameFill, color: coral, size: 19),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Thống kê calo tập luyện',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${numFmt.format(weeklyGoalKcal.round())} kcal',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            'Mục tiêu / tuần',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${numFmt.format(thisWeekKcal.round())} kcal',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: coral,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            '$thisWeekMinutes phút đã tập',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _SevenDayDotRow(
                  values: dayKcal,
                  activeColor: coral,
                  formatter: (v) => v > 0 ? numFmt.format(v.round()) : '0',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Xu hướng tập luyện của bạn
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _statsCardBg(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _statsBorder(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Xu hướng tập luyện của bạn',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                _TrendCompareBar(
                  title: 'CALO TẬP LUYỆN TUẦN NÀY',
                  valueLabel: '${numFmt.format(thisWeekKcal.round())} kcal',
                  ratio: math.max(thisWeekKcal, lastWeekKcal) > 0
                      ? thisWeekKcal / math.max(thisWeekKcal, lastWeekKcal)
                      : 0,
                  color: coral,
                ),
                const SizedBox(height: 14),
                _TrendCompareBar(
                  title: 'CALO TẬP LUYỆN TUẦN TRƯỚC',
                  valueLabel: '${numFmt.format(lastWeekKcal.round())} kcal',
                  ratio: math.max(thisWeekKcal, lastWeekKcal) > 0
                      ? lastWeekKcal / math.max(thisWeekKcal, lastWeekKcal)
                      : 0,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 3. THỐNG KÊ BƯỚC CHÂN
// ============================================================================

class ProfileStepsStatsScreen extends ConsumerStatefulWidget {
  const ProfileStepsStatsScreen({super.key});

  @override
  ConsumerState<ProfileStepsStatsScreen> createState() =>
      _ProfileStepsStatsScreenState();
}

class _ProfileStepsStatsScreenState
    extends ConsumerState<ProfileStepsStatsScreen> {
  int _weekOffset = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final green = const Color(0xFF22C55E);
    final today = localDateOnly(ref.watch(localClockProvider));
    final currentStart = weekStart(today).add(Duration(days: _weekOffset * 7));
    final prevStart = currentStart.subtract(const Duration(days: 7));
    final currentEnd = currentStart.add(const Duration(days: 6));

    final allSteps = ref.watch(stepHistoryProvider).value ?? const <StepDay>[];
    final byDay = {for (final s in allSteps) s.day: s.steps};

    final thisWeekSteps = <double>[];
    final prevWeekSteps = <double>[];
    for (var i = 0; i < 7; i++) {
      thisWeekSteps.add(
        (byDay[localDateKey(currentStart.add(Duration(days: i)))] ?? 0)
            .toDouble(),
      );
      prevWeekSteps.add(
        (byDay[localDateKey(prevStart.add(Duration(days: i)))] ?? 0).toDouble(),
      );
    }
    final thisRecorded = thisWeekSteps.where((v) => v > 0).toList();
    final prevRecorded = prevWeekSteps.where((v) => v > 0).toList();
    final thisAvg = thisRecorded.isEmpty
        ? 0.0
        : thisRecorded.fold(0.0, (a, b) => a + b) / thisRecorded.length;
    final prevAvg = prevRecorded.isEmpty
        ? 0.0
        : prevRecorded.fold(0.0, (a, b) => a + b) / prevRecorded.length;
    const stepGoal = 5000.0;
    final numFmt = NumberFormat('#,##0', 'vi');

    return Scaffold(
      backgroundColor: _statsCanvasBg(context),
      appBar: AppBar(
        backgroundColor: _statsCanvasBg(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Bước chân',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _DateSwitcherRow(
            label:
                '${DateFormat('dd/MM').format(currentStart)} – ${DateFormat('dd/MM').format(currentEnd)}',
            onPrev: () => setState(() => _weekOffset--),
            onNext: _weekOffset < 0
                ? () => setState(() => _weekOffset++)
                : null,
          ),
          const SizedBox(height: 14),
          Container(
            height: 200,
            padding: const EdgeInsets.fromLTRB(12, 18, 16, 12),
            decoration: BoxDecoration(
              color: _statsCardBg(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _statsBorder(context)),
            ),
            child: _WeeklyBarChart(
              values: thisWeekSteps,
              barColor: green,
              targetLine: stepGoal,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _statsCardBg(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _statsBorder(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: green.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(AppIcons.footprints, color: green, size: 19),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Thống kê bước chân',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Mục tiêu: ${numFmt.format(stepGoal.round())} bước/ngày',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            thisRecorded.isEmpty
                                ? '—'
                                : '${numFmt.format(thisAvg.round())} bước/ngày',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: green,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            'Trung bình tuần này',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            prevRecorded.isEmpty
                                ? '—'
                                : '${numFmt.format(prevAvg.round())} bước/ngày',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            'Trung bình tuần trước',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _SevenDayDotRow(
                  values: thisWeekSteps,
                  activeColor: green,
                  threshold: stepGoal,
                  formatter: (v) => v > 0 ? numFmt.format(v.round()) : '-',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const HealthConnectStepsCard(),
          const SizedBox(height: 16),
          // Bước chân & mức độ hoạt động reference card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _statsCardBg(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _statsBorder(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bước chân & mức độ hoạt động',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                for (final tier in const [
                  ('ÍT VẬN ĐỘNG', '< 3.000', Color(0xFFEF4444)),
                  ('NHẸ NHÀNG', '3.000 – 6.499', Color(0xFFF59E0B)),
                  ('TRUNG BÌNH', '6.500 – 9.999', Color(0xFF3B82F6)),
                  ('RẤT NĂNG ĐỘNG', '10.000 – 12.499', Color(0xFF22C55E)),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: tier.$3.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            tier.$1,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: tier.$3,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          tier.$2,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 4. THỐNG KÊ CÂN NẶNG & CHỈ SỐ BMI
// ============================================================================

class ProfileWeightStatsScreen extends ConsumerWidget {
  const ProfileWeightStatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final green = const Color(0xFF22C55E);
    final accent = JournalMacroColors.energy(theme.brightness);
    final profile = ref.watch(userProfileProvider).value;
    final page = ref.watch(bodyMetricPageProvider(null)).value;
    final metrics = page?.metrics ?? const <BodyMetric>[];
    final numFmt = NumberFormat('0.#', 'vi');

    final current = metrics.isNotEmpty ? metrics.first : null;
    final initial = metrics.isNotEmpty ? metrics.last : null;
    final delta = (current != null && initial != null)
        ? current.weightKg - initial.weightKg
        : 0.0;

    final heightCm = profile?.heightCm;
    final bmi = (current != null && heightCm != null && heightCm > 0)
        ? ProfileValidation.bmi(weightKg: current.weightKg, heightCm: heightCm)
        : null;
    final bmiCategory = bmi == null
        ? null
        : bmi < 18.5
        ? 'Thiếu cân'
        : bmi < 23
        ? 'Bình thường'
        : bmi < 25
        ? 'Thừa cân'
        : 'Béo phì';

    Future<void> addOrEditWeight({BodyMetric? metric}) async {
      final uid = ref.read(authSessionProvider).value?.uid;
      if (uid == null) return;
      final saved = await showDialog<BodyMetricDraft>(
        context: context,
        barrierDismissible: false,
        builder: (_) => BodyMetricFormDialog(
          metric: metric,
          onSave: (draft) async {
            final ctrl = ref.read(profileControllerProvider.notifier);
            return metric == null
                ? ctrl.addBodyMetric(draft)
                : ctrl.updateBodyMetric(metricId: metric.id, draft: draft);
          },
        ),
      );
      if (saved != null && context.mounted) {
        ref.invalidate(bodyMetricPageProvider(null));
        ref.invalidate(weeklyLogsProvider);
      }
    }

    Future<void> deleteWeight(BodyMetric metric) async {
      final deleted = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => DeleteBodyMetricDialog(
          metric: metric,
          onDelete: () => ref
              .read(profileControllerProvider.notifier)
              .deleteBodyMetric(metric.id),
        ),
      );
      if (deleted == true && context.mounted) {
        ref.invalidate(bodyMetricPageProvider(null));
        ref.invalidate(weeklyLogsProvider);
      }
    }

    return Scaffold(
      backgroundColor: _statsCanvasBg(context),
      appBar: AppBar(
        backgroundColor: _statsCanvasBg(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Thống kê cân nặng',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: 'Thêm cân nặng',
            icon: const Icon(AppIcons.plus),
            onPressed: () => addOrEditWeight(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // 3 stat summary cards: BAN ĐẦU | HIỆN TẠI | THAY ĐỔI
          Row(
            children: [
              Expanded(
                child: _StatMiniCard(
                  label: 'BAN ĐẦU',
                  value: initial == null
                      ? '—'
                      : '${numFmt.format(initial.weightKg)} kg',
                  valueColor: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatMiniCard(
                  label: 'HIỆN TẠI',
                  value: current == null
                      ? '—'
                      : '${numFmt.format(current.weightKg)} kg',
                  valueColor: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatMiniCard(
                  label: 'THAY ĐỔI',
                  value: current == null
                      ? '—'
                      : '${delta > 0 ? '+' : ''}${numFmt.format(delta)} kg',
                  valueColor: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 46,
            child: FilledButton.icon(
              key: const ValueKey('add-metric'),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
              ),
              onPressed: () => addOrEditWeight(),
              icon: const Icon(AppIcons.plus, size: 18),
              label: const Text(
                'Cập nhật cân nặng mới',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 18),
          // Chỉ số BMI card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _statsCardBg(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _statsBorder(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Chỉ số BMI',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'BMI',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                AppIcons.circleCheck,
                                size: 18,
                                color: bmi != null ? green : Colors.grey,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  bmi == null
                                      ? 'Chưa đủ dữ liệu'
                                      : '${numFmt.format(bmi)} · $bmiCategory',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Xu hướng',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          current == null
                              ? '—'
                              : '${delta > 0 ? '+' : ''}${numFmt.format(delta)} kg',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (metrics.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 140,
                    child: _WeightMiniLineChart(
                      metrics: metrics.reversed.toList(),
                      lineColor: green,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          // Nhật ký cân nặng
          Text(
            'Nhật ký cân nặng',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          if (metrics.isEmpty)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: _statsCardBg(context),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _statsBorder(context)),
              ),
              child: Text(
                'Chưa có lần cân nào. Bấm "Cập nhật cân nặng mới" để bắt đầu theo dõi.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: _statsCardBg(context),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _statsBorder(context)),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < metrics.length; i++) ...[
                    if (i > 0)
                      Divider(height: 1, color: _statsBorder(context)),
                    ListTile(
                      title: Text(
                        '${numFmt.format(metrics[i].weightKg)} kg',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        DateFormat('dd/MM/yyyy · HH:mm')
                            .format(metrics[i].measuredAt),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            key: ValueKey('edit-metric-${metrics[i].id}'),
                            tooltip: 'Sửa',
                            icon: const Icon(AppIcons.squarePen, size: 18),
                            onPressed: () =>
                                addOrEditWeight(metric: metrics[i]),
                          ),
                          IconButton(
                            key: ValueKey('delete-metric-${metrics[i].id}'),
                            tooltip: 'Xóa',
                            icon: const Icon(AppIcons.trash2, size: 18),
                            onPressed: () => deleteWeight(metrics[i]),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ============================================================================
// SHARED HELPER WIDGETS
// ============================================================================

class _DateSwitcherRow extends StatelessWidget {
  const _DateSwitcherRow({
    required this.label,
    required this.onPrev,
    this.onNext,
  });

  final String label;
  final VoidCallback onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        IconButton(
          onPressed: onPrev,
          icon: const Icon(AppIcons.chevronLeft, size: 20),
          style: IconButton.styleFrom(
            backgroundColor: _statsCardBg(context),
            side: BorderSide(color: _statsBorder(context)),
          ),
        ),
        Expanded(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        IconButton(
          onPressed: onNext,
          icon: const Icon(AppIcons.chevronRight, size: 20),
          style: IconButton.styleFrom(
            backgroundColor: _statsCardBg(context),
            side: BorderSide(color: _statsBorder(context)),
          ),
        ),
      ],
    );
  }
}

class _MacroSummaryCol extends StatelessWidget {
  const _MacroSummaryCol({
    required this.icon,
    required this.color,
    required this.label,
    required this.grams,
    required this.shareText,
  });

  final IconData icon;
  final Color color;
  final String label, grams, shareText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            grams,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: _statsSubBg(context),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              shareText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroSelectorPills extends StatelessWidget {
  const _MacroSelectorPills({required this.selected, required this.onSelect});

  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    final items = [
      (0, 'Chất đạm', AppIcons.zapFill, JournalMacroColors.protein(b)),
      (1, 'Đường bột', AppIcons.wheatFill, JournalMacroColors.carbs(b)),
      (2, 'Chất béo', AppIcons.dropFill, JournalMacroColors.fat(b)),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                showCheckmark: false,
                avatar: Icon(
                  item.$3,
                  size: 15,
                  color: selected == item.$1 ? Colors.white : item.$4,
                ),
                label: Text(item.$2),
                selected: selected == item.$1,
                selectedColor: item.$4,
                backgroundColor: _statsSubBg(context),
                side: BorderSide.none,
                shape: const StadiumBorder(),
                labelStyle: TextStyle(
                  color: selected == item.$1
                      ? Colors.white
                      : Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
                onSelected: (_) => onSelect(item.$1),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatMiniCard extends StatelessWidget {
  const _StatMiniCard({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label, value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: _statsCardBg(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _statsBorder(context)),
      ),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: valueColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompareNutrientRow extends StatelessWidget {
  const _CompareNutrientRow(
    this.label,
    this.total,
    this.target, {
    this.bold = false,
    this.indent = false,
  });

  final String label, total, target;
  final bool bold, indent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(indent ? 14 : 0, 8, 0, 8),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                color: indent
                    ? theme.colorScheme.onSurfaceVariant
                    : theme.colorScheme.onSurface,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              total,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              target,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyBarChart extends StatelessWidget {
  const _WeeklyBarChart({
    required this.values,
    required this.barColor,
    required this.targetLine,
    this.negativeColor,
    this.allowNegative = false,
  });

  final List<double> values;
  final Color barColor;
  final Color? negativeColor;
  final double targetLine;
  final bool allowNegative;

  double _niceStep(double span) {
    if (span <= 0) return 50;
    final raw = span / 4.0;
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final norm = raw / mag;
    if (norm <= 1.0) return mag;
    if (norm <= 2.0) return 2.0 * mag;
    if (norm <= 2.5) return 2.5 * mag;
    if (norm <= 5.0) return 5.0 * mag;
    return 10.0 * mag;
  }

  String _formatAxisTick(double v) {
    if (v.abs() < 0.001) return '0';
    final sign = v < 0 ? '-' : '';
    final abs = v.abs();
    if (abs >= 1000) {
      final k = abs / 1000.0;
      final isWhole = (k - k.roundToDouble()).abs() < 0.01;
      final txt = isWhole
          ? k.round().toString()
          : k.toStringAsFixed(1).replaceAll('.', ',');
      return '$sign${txt}K';
    }
    return '$sign${abs.round()}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rawMax = values.fold(targetLine, (m, v) => math.max(m, v));
    final rawMin = allowNegative
        ? values.fold(0.0, (m, v) => math.min(m, v))
        : 0.0;
    final rawPosBound = allowNegative
        ? math.max(rawMax, 0.0)
        : (rawMax <= 0 ? 100.0 : rawMax * 1.12);
    final rawNegBound = allowNegative ? math.min(rawMin * 1.12, -200.0) : 0.0;
    final interval = _niceStep(rawPosBound - rawNegBound);
    final maxY = allowNegative
        ? (rawPosBound <= 0
              ? 0.0
              : (rawPosBound / interval).ceil() * interval)
        : math.max(interval, (rawPosBound / interval).ceil() * interval);
    final minY = allowNegative
        ? (rawNegBound / interval).floor() * interval
        : 0.0;

    return BarChart(
      BarChartData(
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: interval,
          getDrawingHorizontalLine: (_) => FlLine(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            HorizontalLine(
              y: targetLine,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
              strokeWidth: 1.5,
              dashArray: [6, 5],
            ),
          ],
        ),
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
              reservedSize: 48,
              interval: interval,
              getTitlesWidget: (v, meta) {
                // Skip any floating-point edge tick not aligned to interval
                final rem = (v / interval).round() * interval - v;
                if (rem.abs() > interval * 0.02) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(
                  meta: meta,
                  space: 6,
                  child: Text(
                    _formatAxisTick(v),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    textAlign: TextAlign.right,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 10.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              getTitlesWidget: (v, meta) {
                final idx = v.round();
                if (idx < 0 || idx >= _dayLabels.length) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    _dayLabels[idx],
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < values.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: values[i],
                  width: 16,
                  color: values[i] < 0
                      ? (negativeColor ?? barColor)
                      : barColor,
                  borderRadius: BorderRadius.circular(6),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _SevenDayDotRow extends StatelessWidget {
  const _SevenDayDotRow({
    required this.values,
    required this.activeColor,
    required this.formatter,
    this.threshold = 1,
  });

  final List<double> values;
  final Color activeColor;
  final double threshold;
  final String Function(double) formatter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Column(
              children: [
                Text(
                  _dayLabels[i],
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: (i < values.length && values[i] >= threshold)
                        ? activeColor
                        : _statsSubBg(context),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  i < values.length ? formatter(values[i]) : '-',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TrendCompareBar extends StatelessWidget {
  const _TrendCompareBar({
    required this.title,
    required this.valueLabel,
    required this.ratio,
    required this.color,
  });

  final String title, valueLabel;
  final double ratio;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            Text(
              valueLabel,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: ratio.clamp(0.0, 1.0),
            minHeight: 10,
            color: color,
            backgroundColor: _statsSubBg(context),
          ),
        ),
      ],
    );
  }
}

class _WeightMiniLineChart extends StatelessWidget {
  const _WeightMiniLineChart({required this.metrics, required this.lineColor});

  final List<BodyMetric> metrics;
  final Color lineColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weights = metrics.map((m) => m.weightKg).toList();
    final minW = weights.reduce(math.min);
    final maxW = weights.reduce(math.max);
    final pad = math.max(1.0, (maxW - minW) * 0.4);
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
        minY: (minW - pad).floorToDouble(),
        maxY: (maxW + pad).ceilToDouble(),
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            color: lineColor,
            barWidth: 2.5,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: true),
          ),
        ],
      ),
    );
  }
}
