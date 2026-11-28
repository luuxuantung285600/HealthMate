import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_icons.dart';
import '../../food_library/presentation/food_nutrition_text.dart';
import '../../nutrition/models/nutrition_models.dart';
import '../../nutrition/presentation/food_photo_thumbnail.dart';
import '../../nutrition/providers/food_photo_provider.dart';
import '../models/meal_timeline.dart';
import 'journal_nutrition_overview.dart';

class HourlyMealTimeline extends StatelessWidget {
  const HourlyMealTimeline({
    required this.day,
    required this.now,
    required this.meals,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    this.onDuplicate,
    super.key,
  });

  final DateTime day, now;
  final List<MealLog> meals;
  final ValueChanged<DateTime>? onAdd;
  final ValueChanged<MealLog> onEdit, onDelete;
  final ValueChanged<MealLog>? onDuplicate;

  @override
  Widget build(BuildContext context) {
    final groups = groupMealsByHour(meals);
    Widget hour(MealHourGroup group) => _HourSection(
      group: group,
      addAt: mealTimeForHour(day, group.hour, now),
      onAdd: onAdd,
      onEdit: onEdit,
      onDelete: onDelete,
      onDuplicate: onDuplicate,
    );
    return Column(
      key: const ValueKey('journal-hourly-timeline'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (meals.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text('Chưa ghi món trong ngày. Nhấn + ở giờ bạn đã ăn.'),
          ),
        if (groups.take(7).any((g) => g.meals.isNotEmpty)) ...[
          for (final group in groups.take(7)) hour(group),
        ] else
          ExpansionTile(
            key: ValueKey((
              'journal-early-hours',
              day.year,
              day.month,
              day.day,
            )),
            tilePadding: EdgeInsets.zero,
            title: const Text('Giờ khuya và sáng sớm · 00:00–06:59'),
            children: [for (final group in groups.take(7)) hour(group)],
          ),
        for (final group in groups.skip(7)) hour(group),
      ],
    );
  }
}

class _HourSection extends StatelessWidget {
  const _HourSection({
    required this.group,
    required this.addAt,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onDuplicate,
  });
  final MealHourGroup group;
  final DateTime? addAt;
  final ValueChanged<DateTime>? onAdd;
  final ValueChanged<MealLog> onEdit, onDelete;
  final ValueChanged<MealLog>? onDuplicate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final label = '${group.hour.toString().padLeft(2, '0')}:00';
    final future = addAt == null;
    final pillColor = isDark
        ? const Color(0xFF1C1B29)
        : theme.colorScheme.surfaceContainer;
    return Padding(
      key: ValueKey('journal-hour-${group.hour}'),
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: pillColor,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: group.meals.isNotEmpty
                    ? SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: TimelineNutrition(
                          key: ValueKey('journal-hour-totals-${group.hour}'),
                          value: group.totals,
                          showEnergy: true,
                          compact: true,
                        ),
                      )
                    : Divider(
                        height: 1,
                        thickness: 1,
                        color: theme.colorScheme.outlineVariant.withValues(
                          alpha: isDark ? 0.28 : 0.55,
                        ),
                      ),
              ),
              const SizedBox(width: 10),
              IconButton.filledTonal(
                key: ValueKey('add-meal-hour-${group.hour}'),
                tooltip: future
                    ? 'Chưa thể ghi món cho $label trong tương lai'
                    : 'Thêm món lúc $label',
                onPressed: future || onAdd == null
                    ? null
                    : () => onAdd!(addAt!),
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  fixedSize: const Size(48, 48),
                  padding: EdgeInsets.zero,
                  backgroundColor: pillColor,
                  foregroundColor: theme.colorScheme.onSurface,
                ),
                icon: const Icon(AppIcons.plus, size: 20),
              ),
            ],
          ),
          if (group.meals.isNotEmpty) ...[
            for (final meal in group.meals)
              Padding(
                key: ValueKey('meal-log-${meal.id}'),
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 4),
                      child: Text(
                        '${DateFormat('HH:mm').format(journalMealTime(meal))} · ${meal.items.length} món',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    for (final (index, item) in meal.items.indexed)
                      _TimelineFoodCard(
                        key: ValueKey('journal-food-${meal.id}-$index'),
                        item: item,
                        onEdit: () => onEdit(meal),
                        menuButton: index == 0
                            ? PopupMenuButton<String>(
                                key: ValueKey('meal-menu-${meal.id}'),
                                tooltip: 'Tùy chọn bữa ăn',
                                padding: EdgeInsets.zero,
                                iconSize: 18,
                                onSelected: (action) {
                                  switch (action) {
                                    case 'edit':
                                      onEdit(meal);
                                    case 'duplicate':
                                      onDuplicate?.call(meal);
                                    case 'delete':
                                      onDelete(meal);
                                  }
                                },
                                itemBuilder: (_) => [
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Sửa'),
                                  ),
                                  if (onDuplicate != null)
                                    const PopupMenuItem(
                                      value: 'duplicate',
                                      child: Text('Nhân bản bữa'),
                                    ),
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Xóa'),
                                  ),
                                ],
                              )
                            : null,
                      ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _TimelineFoodCard extends ConsumerWidget {
  const _TimelineFoodCard({
    required this.item,
    required this.onEdit,
    this.menuButton,
    super.key,
  });
  final MealItemSnapshot item;
  final VoidCallback onEdit;
  final Widget? menuButton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final photo = ref.watch(foodPhotoProvider((item.foodId, item.name)));
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                item.name,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (menuButton != null)
              SizedBox(width: 28, height: 28, child: menuButton!),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${snapshotQuantityLabel(item)} · ${item.hasNutritionData ? '${foodNumber(item.nutrition.kcal)} kcal' : 'Chưa có dinh dưỡng'}${item.isEstimated ? ' · Ước tính' : ''}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (item.hasNutritionData) ...[
          const SizedBox(height: 8),
          TimelineNutrition(value: item.nutrition),
        ],
      ],
    );
    return Card(
      elevation: 0,
      color: isDark
          ? const Color(0xFF191826)
          : theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final vertical =
                  constraints.maxWidth < 260 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.4;
              if (photo == null) return content;
              final thumbnail = FoodPhotoThumbnail(
                foodId: item.foodId,
                foodName: item.name,
                size: vertical ? 76 : 68,
              );
              return vertical
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        thumbnail,
                        const SizedBox(height: 10),
                        content,
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        thumbnail,
                        const SizedBox(width: 14),
                        Expanded(child: content),
                      ],
                    );
            },
          ),
        ),
      ),
    );
  }
}

class TimelineNutrition extends StatelessWidget {
  const TimelineNutrition({
    required this.value,
    this.showEnergy = false,
    this.compact = false,
    super.key,
  });
  final NutritionTotals value;
  final bool showEnergy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    final items = [
      if (showEnergy)
        (
          'Năng lượng',
          AppIcons.flameFill,
          JournalMacroColors.energy(b),
          '${foodNumber(value.kcal)} kcal',
        ),
      (
        'Đạm',
        AppIcons.zapFill,
        JournalMacroColors.protein(b),
        macroAmount(value.proteinG, value.proteinKnown),
      ),
      (
        'Carb',
        AppIcons.wheatFill,
        JournalMacroColors.carbs(b),
        macroAmount(value.carbsG, value.carbsKnown),
      ),
      (
        'Chất béo',
        AppIcons.dropFill,
        JournalMacroColors.fat(b),
        macroAmount(value.fatG, value.fatKnown),
      ),
    ];

    Widget chip((String, IconData, Color, String) entry) {
      final (label, icon, color, amount) = entry;
      return Semantics(
        label: '$label $amount',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: compact ? 15 : 17),
            const SizedBox(width: 4),
            Text(
              amount,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );
    }

    if (compact) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            chip(items[i]),
          ],
        ],
      );
    }
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      children: [for (final entry in items) chip(entry)],
    );
  }
}
