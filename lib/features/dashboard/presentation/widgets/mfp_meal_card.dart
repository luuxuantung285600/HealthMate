import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../journal/presentation/journal_nutrition_overview.dart';
import '../../../nutrition/models/food_photo.dart';
import '../../../nutrition/models/nutrition_models.dart';
import '../../../nutrition/presentation/food_photo_thumbnail.dart';
import '../../../nutrition/providers/food_photo_provider.dart';

class MfpMealCard extends ConsumerWidget {
  const MfpMealCard({
    required this.icon,
    required this.mealName,
    required this.onLogTap,
    this.accent,
    this.summary,
    this.totals,
    this.recentMealHint,
    this.onQuickAddTap,
    this.onView,
    this.items = const [],
    this.embedded = false,
    super.key,
  });

  final IconData icon;
  final Color? accent;
  final String mealName;
  final String? summary, recentMealHint;
  final NutritionTotals? totals;
  final VoidCallback? onLogTap, onQuickAddTap, onView;
  final List<MealItemSnapshot> items;
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final hasItems = items.isNotEmpty;
    final kcalNumber = NumberFormat('#,##0', 'vi');
    final gramNumber = NumberFormat('0.#', 'vi');

    // Only pick a real food photo from items logged by the user; leave empty if none.
    FoodPhoto? realPhoto;
    for (final item in items) {
      final photo = ref.watch(foodPhotoProvider((item.foodId, item.name)));
      if (photo != null) {
        realPhoto = photo;
        break;
      }
    }

    final cardBg = isDark ? const Color(0xFF191726) : const Color(0xFFF4F1FE);
    final pillBg = isDark ? const Color(0xFF252238) : Colors.white;
    final foodLine = hasItems
        ? items.map((i) => i.name).take(3).join(', ')
        : (summary ?? 'Chưa ghi món');

    final content = InkWell(
      onTap: onView ?? onLogTap,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      // Checkbox status badge + Meal name pill
                      InkWell(
                        onTap: onLogTap,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(5, 5, 12, 5),
                          decoration: BoxDecoration(
                            color: pillBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: hasItems
                                      ? const Color(0xFFFF8659)
                                      : scheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Icon(
                                  hasItems
                                      ? AppIcons.checkBold
                                      : AppIcons.plusBold,
                                  size: 15,
                                  color: hasItems
                                      ? Colors.white
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                mealName,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: scheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Kcal pill
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: pillBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              AppIcons.flameFill,
                              size: 15,
                              color: JournalMacroColors.energy(
                                theme.brightness,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              hasItems && totals != null
                                  ? '${kcalNumber.format(totals!.kcal)} kcal'
                                  : '0 kcal',
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: scheme.onSurface,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (recentMealHint != null && onQuickAddTap != null)
                        PopupMenuButton<String>(
                          tooltip: 'Tùy chọn $mealName',
                          padding: EdgeInsets.zero,
                          iconSize: 18,
                          onSelected: (_) => onQuickAddTap!(),
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'copy',
                              child: Text(
                                'Ghi lại bữa hôm trước: $recentMealHint',
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    foodLine,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontSize: 15,
                      fontWeight: hasItems ? FontWeight.w600 : FontWeight.w500,
                      color: hasItems
                          ? scheme.onSurface
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                  if (hasItems && totals != null) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 14,
                      runSpacing: 4,
                      children: [
                        _MacroChip(
                          icon: AppIcons.zapFill,
                          color: JournalMacroColors.protein(theme.brightness),
                          value: totals!.proteinKnown
                              ? '${gramNumber.format(totals!.proteinG)}g'
                              : '—',
                        ),
                        _MacroChip(
                          icon: AppIcons.wheatFill,
                          color: JournalMacroColors.carbs(theme.brightness),
                          value: totals!.carbsKnown
                              ? '${gramNumber.format(totals!.carbsG)}g'
                              : '—',
                        ),
                        _MacroChip(
                          icon: AppIcons.dropFill,
                          color: JournalMacroColors.fat(theme.brightness),
                          value: totals!.fatKnown
                              ? '${gramNumber.format(totals!.fatG)}g'
                              : '—',
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (realPhoto != null) ...[
              const SizedBox(width: 12),
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.35 : 0.1,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: FoodPhotoImage(
                    photo: realPhoto,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (embedded) return content;
    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }
}

class _MacroChip extends StatelessWidget {
  const _MacroChip({
    required this.icon,
    required this.color,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 4),
        Text(
          value,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurface,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
