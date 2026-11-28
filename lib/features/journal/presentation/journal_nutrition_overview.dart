import '../../../core/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/local_date_key.dart';
import '../../../core/widgets/confirmed_save.dart';
import '../../../shared/providers/local_clock_provider.dart';
import '../../nutrition/models/nutrition_models.dart';
import '../../food_library/presentation/food_nutrition_text.dart';
import '../../nutrition_targets/models/nutrition_target.dart';
import '../../nutrition_targets/providers/nutrition_target_providers.dart';
import '../../nutrition_targets/presentation/nutrition_target_form.dart';
import '../../wellness/providers/energy_providers.dart';

/// Distinct semantic nutrition colors used across the Journal bar and timeline.
abstract final class JournalMacroColors {
  static Color energy(Brightness b) =>
      b == Brightness.dark ? const Color(0xFFA97DFF) : const Color(0xFF7C4DFF);
  static Color protein(Brightness b) =>
      b == Brightness.dark ? const Color(0xFFF2645D) : const Color(0xFFE04848);
  static Color carbs(Brightness b) =>
      b == Brightness.dark ? const Color(0xFF5294FF) : const Color(0xFF2D74EE);
  static Color fat(Brightness b) =>
      b == Brightness.dark ? const Color(0xFFF5B433) : const Color(0xFFD98A00);
  static Color fiber(Brightness b) =>
      b == Brightness.dark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A);
  static Color sugar(Brightness b) =>
      b == Brightness.dark ? const Color(0xFFF472B6) : const Color(0xFFDB2777);
  static Color salt(Brightness b) =>
      b == Brightness.dark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
}

class _CompactDiaryMacroStrip extends StatefulWidget {
  const _CompactDiaryMacroStrip({
    required this.primaryMetrics,
    required this.secondaryMetrics,
    required this.onOpenDetails,
  });

  final List<(String, double?, double?, IconData, Color)> primaryMetrics;
  final List<(String, double?, double?, IconData, Color)> secondaryMetrics;
  final VoidCallback onOpenDetails;

  @override
  State<_CompactDiaryMacroStrip> createState() =>
      _CompactDiaryMacroStripState();
}

class _CompactDiaryMacroStripState extends State<_CompactDiaryMacroStrip> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final metrics = _page == 0
        ? widget.primaryMetrics
        : widget.secondaryMetrics;
    final trackColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFFE5E7EB);

    return GestureDetector(
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        if (v < -120 && _page == 0) setState(() => _page = 1);
        if (v > 120 && _page == 1) setState(() => _page = 0);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(1);
              final columns = scale > 1.7
                  ? 1
                  : (constraints.maxWidth >= 250 && scale <= 1.35)
                  ? metrics.length
                  : 2;
              String amount(double? value) => value == null
                  ? '—'
                  : NumberFormat('#,##0.#', 'vi').format(value);
              String semanticAmount(double? value) =>
                  value == null ? '—' : NumberFormat('0.#', 'vi').format(value);

              Widget cell((String, double?, double?, IconData, Color) entry) {
                final (label, value, goal, icon, color) = entry;
                final progress = value == null || goal == null || goal <= 0
                    ? 0.0
                    : (value / goal).clamp(0.0, 1.0);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(icon, color: color, size: 15),
                        const SizedBox(width: 4),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '${amount(value)} / ${amount(goal)}',
                              key: label == 'kcal'
                                  ? const ValueKey('nutrition-daily-totals')
                                  : ValueKey('journal-progress-$label'),
                              semanticsLabel:
                                  '${semanticAmount(value)} ${label == 'kcal' ? 'kcal' : 'g'} / ${semanticAmount(goal)} ${label == 'kcal' ? 'kcal' : 'g'}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Semantics(
                      label:
                          '$label ${amount(value)} trên mục tiêu ${amount(goal)}',
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          minHeight: 4.5,
                          backgroundColor: trackColor,
                          color: color,
                          value: progress,
                        ),
                      ),
                    ),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var start = 0; start < metrics.length; start += columns) ...[
                    if (start > 0) const SizedBox(height: 10),
                    Row(
                      children: [
                        for (
                          var i = start;
                          i < start + columns && i < metrics.length;
                          i++
                        ) ...[
                          if (i > start) const SizedBox(width: 10),
                          Expanded(child: cell(metrics[i])),
                        ],
                      ],
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const SizedBox(width: 36),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 2; i++)
                      GestureDetector(
                        onTap: () => setState(() => _page = i),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 4,
                          ),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: _page == i ? 7 : 6,
                            height: _page == i ? 7 : 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _page == i
                                  ? JournalMacroColors.energy(theme.brightness)
                                  : theme.colorScheme.onSurfaceVariant
                                        .withValues(alpha: 0.35),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(
                width: 36,
                height: 28,
                child: IconButton(
                  key: const ValueKey('journal-nutrition-details'),
                  tooltip: 'Chi tiết dinh dưỡng',
                  padding: EdgeInsets.zero,
                  iconSize: 18,
                  onPressed: widget.onOpenDetails,
                  icon: Icon(
                    AppIcons.ellipsis,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The diary and its applicable target share one overview, with independent
/// loading/errors. Never turn stale AsyncValue data into a confirmed total.
class JournalNutritionOverview extends ConsumerWidget {
  const JournalNutritionOverview({
    required this.day,
    required this.meals,
    this.compact = false,
    super.key,
  });
  final DateTime day;
  final AsyncValue<List<MealLog>> meals;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = localDateKey(day);
    final targetState = ref.watch(nutritionTargetProvider(key));
    final budgetState = ref.watch(dailyEnergyBudgetProvider(key));
    final budget = !budgetState.isLoading && !budgetState.hasError
        ? budgetState.value
        : null;
    final targetReady = !targetState.isLoading && !targetState.hasError;
    final target = targetReady ? targetState.value : null;
    final totals = !meals.isLoading && !meals.hasError && meals.value != null
        ? totalMealNutrition(meals.value!)
        : null;
    final n = NumberFormat('0.#', 'vi');
    final theme = Theme.of(context);
    final today = localDateKey(ref.watch(localClockProvider));
    String amount(double? value) => value == null ? '—' : n.format(value);
    String goal(double? value) => value == null ? '—' : n.format(value);
    String comparison(double recorded, double goal, String unit) {
      final result = TargetComparison(recorded: recorded, target: goal);
      return result.excess > 0
          ? 'Vượt ${amount(result.excess)} $unit'
          : 'Còn ${amount(result.remaining)} $unit';
    }

    final macros = [
      (
        'Đạm',
        totals?.proteinKnown == false ? null : totals?.proteinG,
        target?.proteinGTarget,
      ),
      (
        'Carb',
        totals?.carbsKnown == false ? null : totals?.carbsG,
        target?.carbsGTarget,
      ),
      (
        'Chất béo',
        totals?.fatKnown == false ? null : totals?.fatG,
        target?.fatGTarget,
      ),
    ];
    if (compact) {
      final isDark = theme.brightness == Brightness.dark;
      final b = theme.brightness;
      return Container(
        key: const ValueKey('daily-summary'),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF171622)
              : theme.colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(
              alpha: isDark ? 0.28 : 0.45,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _CompactDiaryMacroStrip(
              primaryMetrics: [
                (
                  'kcal',
                  totals?.kcal,
                  budget?.kcalTarget,
                  AppIcons.flameFill,
                  JournalMacroColors.energy(b),
                ),
                (
                  'Đạm',
                  totals?.proteinKnown == false ? null : totals?.proteinG,
                  target?.proteinGTarget,
                  AppIcons.zapFill,
                  JournalMacroColors.protein(b),
                ),
                (
                  'Carb',
                  totals?.carbsKnown == false ? null : totals?.carbsG,
                  target?.carbsGTarget,
                  AppIcons.wheatFill,
                  JournalMacroColors.carbs(b),
                ),
                (
                  'Chất béo',
                  totals?.fatKnown == false ? null : totals?.fatG,
                  target?.fatGTarget,
                  AppIcons.dropFill,
                  JournalMacroColors.fat(b),
                ),
              ],
              secondaryMetrics: [
                (
                  'Chất xơ',
                  totals?.fiberKnown == true ? totals?.fiberG : null,
                  target?.fiberGTarget,
                  AppIcons.leaf,
                  JournalMacroColors.fiber(b),
                ),
                (
                  'Đường',
                  totals?.totalSugarG,
                  target?.sugarGLimit,
                  AppIcons.sparklesFill,
                  JournalMacroColors.sugar(b),
                ),
                (
                  'Muối',
                  totals?.saltEquivalentG,
                  target?.saltGLimit,
                  AppIcons.dropFill,
                  JournalMacroColors.salt(b),
                ),
              ],
              onOpenDetails: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (_) => AccountBoundDialog(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: [
                        JournalNutritionOverview(day: day, meals: meals),
                        if (target != null)
                          Text(
                            'Mục tiêu áp dụng từ ${target.effectiveFromDateKey} · Bạn tự thiết lập',
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (meals.isLoading)
              const Text('Đang tải nhật ký; chưa tính còn/vượt.'),
            if (meals.hasError)
              const Text('Chưa tải được nhật ký; chưa tính còn/vượt.'),
            if (targetState.isLoading) const Text('Đang tải mục tiêu…'),
            if (targetState.hasError)
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Chưa tải được mục tiêu. Tổng đã ghi vẫn được giữ.',
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('retry-journal-target'),
                    tooltip: 'Thử tải lại mục tiêu',
                    onPressed: () =>
                        ref.invalidate(nutritionTargetProvider(key)),
                    icon: const Icon(AppIcons.refreshCw),
                  ),
                ],
              ),
            if (budgetState.hasError && target != null)
              TextButton(
                onPressed: () => retryEnergyBudget(ref, key),
                child: const Text('Chưa tải đủ ngân sách · Thử lại'),
              ),
            if (budget?.hasUnappliedAdjustment == true)
              Text(budget!.explanation),
            if (budget != null && budget.adjustmentKcal > 0)
              Text(
                'Gốc ${amount(target?.kcalTarget)} + vận động đã xác nhận ${amount(budget.adjustmentKcal)} kcal · ước tính',
              ),
            if (targetReady && target == null)
              TextButton(
                key: ValueKey('edit-nutrition-target-$key'),
                onPressed: () => openNutritionTargetForm(context, ref, null),
                child: const Text('Chưa đặt mục tiêu'),
              ),
          ],
        ),
      );
    }
    return Card(
      key: const ValueKey('daily-summary'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Đã ghi / mục tiêu', style: theme.textTheme.labelMedium),
            Text(
              '${amount(totals?.kcal)} kcal / ${goal(budget?.kcalTarget)} kcal',
              key: const ValueKey('nutrition-daily-totals'),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            if (totals != null && budget != null)
              Text(comparison(totals.kcal, budget.kcalTarget, 'kcal')),
            if (budget != null && budget.adjustmentKcal > 0)
              Text(
                'Gốc ${amount(target?.kcalTarget)} + vận động đã xác nhận ${amount(budget.adjustmentKcal)} kcal · ước tính',
              ),
            if (budget?.hasUnappliedAdjustment == true)
              Text(budget!.explanation),
            if (budgetState.hasError && target != null)
              TextButton(
                onPressed: () => retryEnergyBudget(ref, key),
                child: const Text('Chưa tải đủ ngân sách · Thử lại'),
              ),
            if (totals != null && meals.value!.isEmpty)
              const Text('Chưa ghi bữa ăn'),
            if (meals.isLoading)
              const Text('Đang tải nhật ký; chưa tính còn/vượt.'),
            if (meals.hasError)
              const Text('Chưa tải được nhật ký; chưa tính còn/vượt.'),
            if (targetState.isLoading) ...[
              const LinearProgressIndicator(),
              const Text('Đang tải mục tiêu…'),
            ] else if (targetState.hasError) ...[
              const Text('Chưa tải được mục tiêu. Tổng đã ghi vẫn được giữ.'),
              TextButton(
                key: const ValueKey('retry-journal-target'),
                onPressed: () => ref.invalidate(nutritionTargetProvider(key)),
                child: const Text('Thử tải lại mục tiêu'),
              ),
            ] else if (target == null)
              const Text('Chưa đặt mục tiêu'),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = MediaQuery.textScalerOf(context).scale(1) > 1.3
                    ? 1
                    : 3;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final macro in macros)
                      SizedBox(
                        width:
                            (constraints.maxWidth - 8 * (columns - 1)) /
                            columns,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(macro.$1, style: theme.textTheme.labelSmall),
                            Text(
                              '${amount(macro.$2)} / ${goal(macro.$3)} g',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
            if (totals != null && !totals.hasCompleteMacros)
              const Text('Dấu —: chưa có số liệu, không phải 0.'),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  key: const ValueKey('journal-nutrition-details'),
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (sheetContext) => AccountBoundDialog(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 12,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Chi tiết dinh dưỡng',
                              style: theme.textTheme.titleLarge,
                            ),
                            Text(DateFormat('dd/MM/yyyy').format(day)),
                            Text(
                              'Chất xơ: ${totals == null ? '—' : macroAmount(totals.fiberG, totals.fiberKnown)}',
                            ),
                            if (totals != null)
                              Text(
                                'Đủ số liệu chất xơ ở ${meals.value!.expand((m) => m.items).where((i) => i.nutrition.fiberKnown).length}/${meals.value!.expand((m) => m.items).length} món đã ghi. Chưa biết không có nghĩa là 0.',
                              ),
                            if (target != null)
                              Text(
                                'Mục tiêu áp dụng từ ${target.effectiveFromDateKey} · Bạn tự thiết lập',
                              ),
                            for (final macro in macros) ...[
                              Text(
                                '${macro.$1}: ${amount(macro.$2)} / ${goal(macro.$3)} g',
                              ),
                              if (macro.$2 != null && macro.$3 != null)
                                Text(comparison(macro.$2!, macro.$3!, 'g')),
                            ],
                            const SizedBox(height: 12),
                            const Text(
                              'Chỉ cộng nhật ký đã ghi; chưa ghi không có nghĩa là chưa ăn. Mục tiêu mới không áp ngược ngày cũ.',
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(sheetContext),
                              child: const Text('Đóng'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  child: const Text('Chi tiết'),
                ),
                if (targetReady)
                  TextButton.icon(
                    key: ValueKey('edit-nutrition-target-$key'),
                    onPressed: () => openNutritionTargetForm(
                      context,
                      ref,
                      key == today ? target : null,
                    ),
                    icon: const Icon(AppIcons.squarePen, size: 18),
                    label: Text(
                      key != today
                          ? 'Thiết lập từ hôm nay'
                          : target == null
                          ? 'Thiết lập mục tiêu'
                          : 'Chỉnh mục tiêu',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
