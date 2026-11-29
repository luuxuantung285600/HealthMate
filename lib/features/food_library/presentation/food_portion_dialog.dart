import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/help_details.dart';
import '../../nutrition/models/food_browse_group.dart';
import '../../nutrition/models/nutrition_models.dart';
import '../../nutrition/models/nutrition_validation.dart';
import '../../nutrition/presentation/food_nutrition_panel.dart';
import '../../nutrition/presentation/food_photo_thumbnail.dart';
import '../../nutrition/presentation/food_selection_theme.dart';
import '../../nutrition/providers/food_photo_provider.dart';
import '../models/food_library_models.dart';
import '../providers/favorite_food_providers.dart';
import 'food_nutrition_text.dart';

Future<double?> askFoodGrams(
  BuildContext context, {
  double initial = 100,
  FoodCatalogItem? food,
}) => showDialog<double>(
  context: context,
  builder: (_) => FoodPortionDialog(initial: initial, food: food),
);

Future<double?> askSnapshotQuantity(
  BuildContext context,
  MealItemSnapshot snapshot,
) => showDialog<double>(
  context: context,
  builder: (_) =>
      FoodPortionDialog(initial: snapshot.quantity, snapshot: snapshot),
);

/// Food detail and portion confirmation share a single scrollable page.
/// Historical entries retain their snapshot when the live catalog changes.
class FoodPortionDialog extends ConsumerStatefulWidget {
  const FoodPortionDialog({
    required this.initial,
    this.food,
    this.snapshot,
    super.key,
  });
  final double initial;
  final FoodCatalogItem? food;
  final MealItemSnapshot? snapshot;
  @override
  ConsumerState<FoodPortionDialog> createState() => _FoodPortionDialogState();
}

class _FoodPortionDialogState extends ConsumerState<FoodPortionDialog> {
  late final TextEditingController _amount;
  late bool _portions;
  bool _showAllIngredients = false;
  final _form = GlobalKey<FormState>();

  double get _portionGrams =>
      widget.food?.hasValidServing == true ? widget.food!.servingGrams! : 100.0;

  @override
  void initState() {
    super.initState();
    _portions = widget.snapshot == null && widget.food != null;
    final initialAmount = _portions
        ? widget.initial / _portionGrams
        : widget.initial;
    _amount = TextEditingController(text: _cleanNumber(initialAmount));
  }

  String _cleanNumber(double v) {
    final rounded = double.parse(v.toStringAsFixed(2));
    return rounded == rounded.roundToDouble()
        ? rounded.round().toString()
        : rounded.toString();
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  double? get _grams {
    final amount = NutritionValidation.parseDecimal(_amount.text);
    return amount == null ? null : amount * (_portions ? _portionGrams : 1);
  }

  void _submit() {
    if (_form.currentState!.validate()) Navigator.pop(context, _grams);
  }

  void _switchUnit(bool portions) {
    if (_portions == portions) return;
    final grams = _grams;
    setState(() {
      _portions = portions;
      _amount.text = grams == null
          ? ''
          : _cleanNumber(grams / (portions ? _portionGrams : 1));
    });
  }

  String? _validate() {
    final error = NutritionValidation.grams(_grams?.toString());
    if (error != null || widget.food == null) return error;
    final nutrition = widget.food!.forGrams(_grams!);
    if ([
          nutrition.kcal,
          nutrition.proteinG,
          nutrition.carbsG,
          nutrition.fatG,
          nutrition.fiberG,
        ].any((value) => !value.isFinite || value < 0) ||
        nutrition.kcal > 10000 ||
        nutrition.proteinG > 1000 ||
        nutrition.carbsG > 1000 ||
        nutrition.fatG > 1000 ||
        nutrition.fiberG > 1000) {
      return 'Khẩu phần vượt giới hạn lưu của một món. Hãy giảm lượng trong bản ghi này.';
    }
    return null;
  }

  NutritionTotals? _nutrition(double? amount) {
    if (amount == null || !amount.isFinite || amount <= 0 || amount > 2000) {
      return null;
    }
    try {
      if (widget.snapshot case final snapshot?) {
        return snapshot.withQuantity(amount).nutrition;
      }
      if (widget.food?.hasNutritionData == true) {
        return widget.food!.forGrams(amount);
      }
    } on FormatException {
      // Damaged snapshots cannot silently turn into live catalog values.
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: foodSelectionTheme(context),
    child: Builder(builder: _buildPage),
  );

  Widget _buildPage(BuildContext context) {
    final food = widget.food;
    final isDrink = food != null && FoodBrowseGroup.drinks.allows(food);
    final snapshot = widget.snapshot;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final grams = _grams;
    final nutrition = _nutrition(grams);
    final canSwitchUnit = food != null;
    final portionUnitLabel = isDrink ? 'ml' : 'g';
    final photoId = food?.id ?? snapshot?.foodId;
    final name = food?.name ?? snapshot?.name;
    final unit = snapshot?.quantityUnitLabel ?? 'g';
    final quantity =
        '${grams == null || !grams.isFinite ? '—' : foodNumber(grams)} $unit';
    final estimated = food?.isEstimated ?? snapshot?.isEstimated ?? true;
    final recipe = food?.recipeIngredients ?? const <FoodRecipeIngredient>[];
    final ingredientLabels = recipe.isNotEmpty
        ? [
            for (final ing in recipe)
              nutrition == null
                  ? ing.name
                  : '${ing.name} (${foodNumber(ing.gramsPer100gYield * grams! / 100)} g)',
          ]
        : (food?.ingredientNames ?? const <String>[]);
    final visibleIngredients = _showAllIngredients
        ? ingredientLabels
        : ingredientLabels.take(4).toList();
    final purple = isDark ? const Color(0xFFA97DFF) : const Color(0xFF7C4DFF);
    final pageBg = isDark ? const Color(0xFF100F18) : theme.colorScheme.surface;
    final surfaceCard = isDark
        ? const Color(0xFF1B1928)
        : theme.colorScheme.surfaceContainerLow;
    final chipBg = isDark
        ? const Color(0xFF252336)
        : theme.colorScheme.surfaceContainerHighest;

    final favList =
        ref.watch(favoriteFoodsProvider(100)).value?.items ?? const [];
    final isFavorite =
        photoId != null && favList.any((item) => item.sourceId == photoId);
    final favBusy = ref.watch(favoriteFoodControllerProvider).isLoading;

    Future<void> toggleFavorite() async {
      if (photoId == null || favBusy) return;
      final kind = food?.dataSource == FoodDataSource.user
          ? FoodSourceKind.custom
          : FoodSourceKind.catalog;
      final ok = await ref
          .read(favoriteFoodControllerProvider.notifier)
          .setFavorite(photoId, !isFavorite, sourceKind: kind);
      if (!context.mounted) return;
      if (ok) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                !isFavorite
                    ? 'Đã lưu vào mục Yêu thích.'
                    : 'Đã bỏ khỏi mục Yêu thích.',
              ),
            ),
          );
      }
    }

    return Dialog.fullscreen(
      backgroundColor: pageBg,
      child: Form(
        key: _form,
        child: Scaffold(
          backgroundColor: pageBg,
          appBar: AppBar(
            backgroundColor: pageBg,
            foregroundColor: theme.colorScheme.onSurface,
            elevation: 0,
            scrolledUnderElevation: 0,
            toolbarHeight: MediaQuery.textScalerOf(context).scale(52),
            leading: IconButton(
              tooltip: 'Quay lại',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(AppIcons.chevronLeft, size: 24),
            ),
            title: const SizedBox.shrink(),
            actions: [
              if (photoId != null)
                IconButton(
                  key: const ValueKey('portion-favorite-toggle'),
                  tooltip: isFavorite ? 'Bỏ yêu thích' : 'Lưu vào Yêu thích',
                  onPressed: favBusy ? null : toggleFavorite,
                  icon: Icon(
                    isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: isFavorite
                        ? const Color(0xFFEF4444)
                        : theme.colorScheme.onSurface,
                    size: 24,
                  ),
                ),
              const SizedBox(width: 6),
            ],
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: surfaceCard,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      snapshot != null && snapshot.quantityUnit != 'g'
                          ? 'Lượng đã ghi'
                          : 'Khẩu phần tùy chỉnh',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: chipBg,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 78,
                            child: TextFormField(
                              key: const ValueKey('meal-grams'),
                              controller: _amount,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                              decoration: const InputDecoration(
                                isDense: true,
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                errorMaxLines: 2,
                                contentPadding: EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                              ),
                              onChanged: (_) => setState(() {}),
                              validator: (_) => _validate(),
                              onFieldSubmitted: (_) => _submit(),
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 22,
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                            color: theme.colorScheme.outlineVariant.withValues(
                              alpha: 0.5,
                            ),
                          ),
                          Expanded(
                            child: canSwitchUnit
                                ? InkWell(
                                    key: const ValueKey('portion-unit'),
                                    onTap: () => _switchUnit(!_portions),
                                    borderRadius: BorderRadius.circular(12),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                        horizontal: 4,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              _portions
                                                  ? '${food.servingLabel ?? 'Phần'} (${foodNumber(_portionGrams)} $portionUnitLabel)'
                                                  : 'Gram ($unit)',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                          ),
                                          Icon(
                                            AppIcons.chevronDown,
                                            size: 18,
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                      horizontal: 4,
                                    ),
                                    child: Text(
                                      isDrink
                                          ? 'Gram ($unit)'
                                          : 'Khẩu phần ($unit)',
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: purple,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(50),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'Xác nhận',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: SingleChildScrollView(
                key: const ValueKey('food-detail-content'),
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (photoId != null && name != null) ...[
                      Center(
                        child: Container(
                          width: 118,
                          height: 118,
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1F1E2E)
                                : const Color(0xFFF1F2F8),
                            borderRadius: BorderRadius.circular(22),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child:
                              ref.watch(foodPhotoProvider((photoId, name))) !=
                                  null
                              ? FoodPhotoThumbnail(
                                  key: const ValueKey('portion-food-photo'),
                                  foodId: photoId,
                                  foodName: name,
                                  size: 118,
                                )
                              : Icon(
                                  AppIcons.bowlFood,
                                  size: 44,
                                  color: theme.colorScheme.onSurfaceVariant
                                      .withValues(alpha: 0.55),
                                ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (name != null)
                      Text(
                        name,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    const SizedBox(height: 20),
                    if (nutrition != null) ...[
                      FoodNutritionPanel(value: nutrition),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            AppIcons.shieldCheck,
                            size: 17,
                            color: isDark
                                ? const Color(0xFF60A5FA)
                                : const Color(0xFF2563EB),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Nguồn: ${food?.sourceLabel ?? snapshot?.sourceLabel ?? 'HealthMate'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: isDark
                                    ? const Color(0xFF60A5FA)
                                    : const Color(0xFF2563EB),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Material(
                        color: surfaceCard,
                        borderRadius: BorderRadius.circular(14),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: const ValueKey('show-food-nutrition'),
                          onTap: () => showFoodNutritionSheet(
                            context,
                            value: nutrition,
                            quantityLabel: quantity,
                            isEstimated: estimated,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Hiển thị giá trị dinh dưỡng',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: purple,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  AppIcons.chevronDown,
                                  size: 18,
                                  color: purple,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                    if (ingredientLabels.isNotEmpty) ...[
                      Row(
                        children: [
                          Text(
                            'Nguyên liệu',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Tooltip(
                            message:
                                'Thành phần theo công thức tham khảo dùng để tính dinh dưỡng.',
                            child: Icon(
                              AppIcons.info,
                              size: 18,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final label in visibleIngredients)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: chipBg,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                label,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (ingredientLabels.length > 4) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () => setState(
                              () => _showAllIngredients = !_showAllIngredients,
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: purple,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                            ),
                            child: Text(
                              _showAllIngredients ? 'Thu gọn' : 'Xem thêm',
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                    ],
                    if (food?.packageLabel != null) ...[
                      Text(
                        food!.packageLabel!,
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (isDrink) ...[
                      Text(
                        'Dinh dưỡng tính theo khối lượng g. Nước uống hằng ngày ghi riêng ở mục Nước.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (food?.servingMetadataInvalid == true) ...[
                      Text(
                        'Khẩu phần chưa rõ. Hãy nhập số gram đã cân.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                    ],
                    Divider(
                      color: theme.colorScheme.outlineVariant.withValues(
                        alpha: 0.35,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Thông tin thực phẩm không chính xác?',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: TextButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          context.push(AppRoutes.support);
                        },
                        icon: Icon(
                          AppIcons.triangleAlert,
                          size: 17,
                          color: isDark
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF2563EB),
                        ),
                        label: Text(
                          'Báo lỗi',
                          style: TextStyle(
                            color: isDark
                                ? const Color(0xFF60A5FA)
                                : const Color(0xFF2563EB),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    HelpDetails(
                      title: food?.originalName != null
                          ? 'Tên gốc và nguồn USDA'
                          : 'Nguồn dinh dưỡng',
                      children: [
                        if (food?.originalName != null)
                          SelectableText(food!.originalName!),
                        Text(
                          food?.sourceLabel ??
                              snapshot?.sourceLabel ??
                              'Chưa có nguồn',
                        ),
                        if (food?.hasValidServing == true)
                          Text(
                            '1 ${food!.servingLabel ?? 'Phần'} = ${foodNumber(food.servingGrams!)} $portionUnitLabel',
                          ),
                        const Text(
                          'Ảnh minh họa không xác định khẩu phần hay lượng calo. Kiểm tra đúng món và cân phần ăn được khi có thể.',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
