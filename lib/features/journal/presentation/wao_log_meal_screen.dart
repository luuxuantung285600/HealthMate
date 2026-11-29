import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_icons.dart';
import '../../food_library/models/food_library_models.dart';
import '../../food_library/presentation/create_custom_food_screen.dart';
import '../../food_library/presentation/food_nutrition_text.dart';
import '../../food_library/presentation/food_portion_dialog.dart';
import '../../food_library/providers/favorite_food_providers.dart';
import '../../food_library/providers/food_library_providers.dart';
import '../../food_scanner/models/barcode_product_models.dart';
import '../../food_scanner/presentation/barcode_product_detail_sheet.dart';
import '../../food_scanner/presentation/barcode_scanner_screen.dart';
import '../../food_scanner/providers/food_scanner_providers.dart';
import '../../nutrition/data/bundled_food_photos.dart';
import '../../nutrition/data/bundled_vietnamese_foods.dart';
import '../../nutrition/models/nutrition_failure.dart';
import '../../nutrition/models/nutrition_models.dart';
import '../../nutrition/presentation/food_photo_thumbnail.dart';
import '../../nutrition/providers/nutrition_providers.dart';
import '../providers/journal_date_provider.dart';
import 'journal_nutrition_overview.dart';

/// Full-screen Wao-style meal logging screen with 3 tabs:
/// - Gần đây (recent items + full app food catalog)
/// - Tạo bởi tôi (Tạo thực phẩm only — no Tạo công thức)
/// - Yêu thích (favorited foods)
class WaoLogMealScreen extends ConsumerStatefulWidget {
  const WaoLogMealScreen({
    this.initialTime,
    this.initialTab = 0,
    this.initialMealType,
    super.key,
  });

  final DateTime? initialTime;
  final int initialTab;
  final MealType? initialMealType;

  @override
  ConsumerState<WaoLogMealScreen> createState() => _WaoLogMealScreenState();
}

class _WaoLogMealScreenState extends ConsumerState<WaoLogMealScreen> {
  late final TextEditingController _searchController;
  late DateTime _selectedTime;
  bool _userChangedTime = false;
  late int _tab;
  String _query = '';
  bool _saving = false;
  String? _pendingOpKey;
  String? _pendingOpId;
  Timer? _onlineSearchDebounce;
  int _onlineSearchGeneration = 0;
  bool _onlineSearching = false;
  List<BarcodeProduct> _onlineProducts = const [];
  List<FoodCatalogItem> _onlineUsdaFoods = const [];
  List<FoodCatalogItem> _bundledFallbackFoods = const [];

  @override
  void initState() {
    super.initState();
    _loadBundledFallback();
    final now = DateTime.now();
    final fallbackDay = ref.read(journalDateProvider);
    _selectedTime =
        widget.initialTime ??
        DateTime(
          fallbackDay.year,
          fallbackDay.month,
          fallbackDay.day,
          now.hour,
          now.minute,
        );
    _tab = widget.initialTab.clamp(0, 2);
    _searchController = TextEditingController();
  }

  Future<void> _loadBundledFallback() async {
    try {
      final foods = await loadBundledVietnameseFoods();
      if (mounted && foods.isNotEmpty) {
        setState(() => _bundledFallbackFoods = foods);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _onlineSearchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _onlineSearchDebounce?.cancel();
    final gen = ++_onlineSearchGeneration;
    final trimmed = value.trim();
    if (trimmed.length < 2) {
      setState(() {
        _query = value;
        _onlineSearching = false;
        _onlineProducts = const [];
        _onlineUsdaFoods = const [];
      });
      return;
    }
    setState(() {
      _query = value;
      _onlineSearching = true;
    });
    _onlineSearchDebounce = Timer(const Duration(milliseconds: 450), () async {
      final productFuture = ref
          .read(barcodeProductServiceProvider)
          .searchProducts(trimmed)
          .catchError((_) => const <BarcodeProduct>[]);
      final usdaFuture = ref
          .read(unifiedFoodSearchProvider)
          .search(query: trimmed, firestoreCatalog: const [], limit: 15)
          .then((outcome) => outcome.results.map((r) => r.food).toList())
          .catchError((_) => const <FoodCatalogItem>[]);
      final combined = await Future.wait([productFuture, usdaFuture]);
      if (!mounted || gen != _onlineSearchGeneration) return;
      setState(() {
        _onlineSearching = false;
        _onlineProducts = combined[0] as List<BarcodeProduct>;
        _onlineUsdaFoods = combined[1] as List<FoodCatalogItem>;
      });
    });
  }

  void _openOnlineProductDetail(BarcodeProduct product) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BarcodeProductDetailSheet(
          product: product,
          directSave: true,
          initialTime: _selectedTime,
        ),
      ),
    );
  }

  String _formatDateTitle(DateTime dt) {
    final now = DateTime.now();
    final isToday = DateUtils.isSameDay(dt, now);
    final dayText = isToday ? 'Hôm nay' : DateFormat('dd/MM').format(dt);
    return '$dayText · ${DateFormat('HH:mm').format(dt)}';
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedTime),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _userChangedTime = true;
      _selectedTime = DateTime(
        _selectedTime.year,
        _selectedTime.month,
        _selectedTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _quickAddFood(FoodCatalogItem food, {double? grams}) async {
    if (_saving) return;
    final portionGrams =
        grams ?? (food.hasValidServing ? food.servingGrams! : 100.0);
    final snapshot = MealItemSnapshot.fromCatalog(food, portionGrams);
    await _saveSnapshot(snapshot);
  }

  Future<void> _openFoodDetail(FoodCatalogItem food) async {
    final initial = food.hasValidServing ? food.servingGrams! : 100.0;
    final grams = await askFoodGrams(context, initial: initial, food: food);
    if (grams == null || !mounted) return;
    await _saveSnapshot(MealItemSnapshot.fromCatalog(food, grams));
  }

  Future<void> _openSnapshotDetail(MealItemSnapshot item) async {
    final qty = await askSnapshotQuantity(context, item);
    if (qty == null || !mounted) return;
    final currentQty = item.quantity > 0 ? item.quantity : 100.0;
    final updated = MealItemSnapshot(
      foodId: item.foodId,
      name: item.name,
      grams: item.quantityUnit == 'g' ? qty : 0,
      quantityUnit: item.quantityUnit,
      quantityValue: item.quantityUnit == 'g' ? null : qty,
      nutrition: item.nutrition.scale(qty / currentQty),
      sourceLabel: item.sourceLabel,
      isEstimated: item.isEstimated,
      hasNutritionData: item.hasNutritionData,
    );
    await _saveSnapshot(updated);
  }

  Future<void> _saveSnapshot(MealItemSnapshot snapshot) async {
    if (_saving) return;
    setState(() => _saving = true);
    final mealType = !_userChangedTime && widget.initialMealType != null
        ? widget.initialMealType!
        : autoMealTypeForTime(_selectedTime);

    // Keep a stable operationId across retries of the same meal attempt so a
    // dropped response never creates a duplicate meal on retry.
    final opKey =
        '${snapshot.foodId}|${snapshot.name}|${snapshot.quantity}|${snapshot.quantityUnit}|${_selectedTime.millisecondsSinceEpoch}';
    if (_pendingOpKey != opKey || _pendingOpId == null) {
      _pendingOpKey = opKey;
      _pendingOpId =
          'wao_meal_${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1 << 30)}';
    }
    final ok = await ref
        .read(nutritionControllerProvider.notifier)
        .addMeal(
          MealDraft(
            type: mealType,
            consumedAt: _selectedTime,
            items: [snapshot],
            source: MealSource.manual,
          ),
          operationId: _pendingOpId,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      _pendingOpKey = null;
      _pendingOpId = null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã thêm ${snapshot.name} vào ${mealType.label} (${DateFormat('HH:mm').format(_selectedTime)}).',
          ),
        ),
      );
    } else {
      final err = ref.read(nutritionControllerProvider).error;
      final message = err is NutritionFailure
          ? err.message
          : 'Chưa thể lưu món ăn. Vui lòng thử lại.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _openScanner(WaoScanMode mode) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BarcodeScannerScreen(
          mode: mode,
          directSave: true,
          initialTime: _selectedTime,
        ),
      ),
    );
  }

  static String _foldVietnamese(String input) {
    const from =
        'àáảãạăằắẳẵặâầấẩẫậđèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵ';
    const to =
        'aaaaaaaaaaaaaaaaadeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyy';
    final lower = input.toLowerCase();
    final sb = StringBuffer();
    for (var i = 0; i < lower.length; i++) {
      final ch = lower[i];
      final idx = from.indexOf(ch);
      sb.write(idx >= 0 ? to[idx] : ch);
    }
    return sb.toString();
  }

  bool _matchesQuery(String name, List<String> alternates) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final foldedQ = _foldVietnamese(q);
    if (name.toLowerCase().contains(q) ||
        _foldVietnamese(name).contains(foldedQ)) {
      return true;
    }
    return alternates.any(
      (a) =>
          a.toLowerCase().contains(q) || _foldVietnamese(a).contains(foldedQ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF100F18) : const Color(0xFFF6F6FA);
    final cardBg = isDark ? const Color(0xFF1A1927) : Colors.white;
    final tileBg = isDark ? const Color(0xFF212032) : Colors.white;
    final purple = isDark ? const Color(0xFFA97DFF) : const Color(0xFF7C4DFF);
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08);

    final catalogAsync = ref.watch(foodCatalogProvider);
    final recentAsync = ref.watch(recentMealItemsProvider);
    final personalAsync = ref.watch(
      foodLibraryProvider((kind: FoodSourceKind.custom, limit: 100)),
    );
    final favoritesAsync = ref.watch(favoriteFoodsProvider(100));

    // Use foodCatalogProvider when ready; fall back to bundled catalog so
    // all 1,600+ foods are always searchable even while Firestore syncs.
    final liveCatalog = catalogAsync.value;
    final allCatalogFoods =
        (liveCatalog != null && liveCatalog.isNotEmpty)
        ? liveCatalog
        : _bundledFallbackFoods;
    final personalFoods = (personalAsync.value?.items ?? const <LibraryEntry>[])
        .whereType<PersonalFood>()
        .map((e) => e.asFood())
        .toList(growable: false);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(AppIcons.chevronLeft),
          onPressed: () => Navigator.pop(context),
        ),
        centerTitle: true,
        title: InkWell(
          onTap: _pickTime,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatDateTitle(_selectedTime),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(AppIcons.chevronDown, size: 16),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Hướng dẫn',
            onPressed: () {
              showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Ghi lại bữa ăn'),
                  content: const Text(
                    'Chạm vào nút + để thêm nhanh 1 khẩu phần chuẩn vào đúng khung giờ đã chọn, hoặc chạm vào tên món để xem chi tiết dinh dưỡng và điều chỉnh khẩu phần.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Đã hiểu'),
                    ),
                  ],
                ),
              );
            },
            icon: Icon(
              AppIcons.info,
              size: 21,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar + Barcode icon button (Images 2, 3, 4)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF191826) : Colors.white,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: purple.withValues(alpha: 0.65),
                        width: 1.4,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        Icon(
                          AppIcons.search,
                          size: 19,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            key: const ValueKey('wao-meal-search'),
                            controller: _searchController,
                            onChanged: _onSearchChanged,
                            style: theme.textTheme.bodyMedium,
                            decoration: InputDecoration(
                              hintText: 'Tìm thực phẩm..',
                              hintStyle: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                        if (_query.isNotEmpty)
                          GestureDetector(
                            onTap: () {
                              _searchController.clear();
                              _onSearchChanged('');
                            },
                            child: Icon(
                              AppIcons.x,
                              size: 16,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton(
                  key: const ValueKey('wao-search-barcode'),
                  tooltip: 'Quét mã vạch',
                  onPressed: () => _openScanner(WaoScanMode.barcode),
                  icon: Icon(
                    AppIcons.scanBarcodeBold,
                    size: 24,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          // 3 Underline Tabs: Gần đây | Tạo bởi tôi | Yêu thích (Images 2, 3, 4)
          Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: dividerColor)),
            ),
            child: Row(
              children: [
                for (final entry in const [
                  (0, 'Gần đây'),
                  (1, 'Tạo bởi tôi'),
                  (2, 'Yêu thích'),
                ])
                  Expanded(
                    child: InkWell(
                      key: ValueKey('wao-meal-tab-${entry.$1}'),
                      onTap: () => setState(() => _tab = entry.$1),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: Text(
                              entry.$2,
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontSize: 14.5,
                                fontWeight: _tab == entry.$1
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: _tab == entry.$1
                                    ? theme.colorScheme.onSurface
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 2.5,
                            width: _tab == entry.$1 ? 86 : 0,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.onSurface,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Tab content
          Expanded(
            child: switch (_tab) {
              0 => _buildRecentAndAllTab(
                context,
                tileBg: tileBg,
                cardBg: cardBg,
                recentItems: recentAsync.value ?? const <MealItemSnapshot>[],
                allFoods: allCatalogFoods,
              ),
              1 => _buildCreatedByMeTab(
                context,
                tileBg: tileBg,
                cardBg: cardBg,
                purple: purple,
                personalFoods: personalFoods,
              ),
              _ => _buildFavoritesTab(
                context,
                tileBg: tileBg,
                cardBg: cardBg,
                purple: purple,
                favorites: favoritesAsync.value?.items ?? const [],
                allFoods: [...personalFoods, ...allCatalogFoods],
              ),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildQuickScanRow(Color tileBg) => Row(
    children: [
      Expanded(
        child: _WaoSquareActionCard(
          key: const ValueKey('wao-tab-barcode'),
          background: tileBg,
          circleColor: const Color(0xFF5C9AFF),
          icon: AppIcons.scanBarcodeBold,
          label: 'Quét mã vạch',
          onTap: () => _openScanner(WaoScanMode.barcode),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: _WaoSquareActionCard(
          key: const ValueKey('wao-tab-photo'),
          background: tileBg,
          circleColor: const Color(0xFF66C46B),
          icon: AppIcons.camera,
          label: 'Nhận diện món ăn',
          onTap: () => _openScanner(WaoScanMode.foodPhoto),
        ),
      ),
    ],
  );

  Widget _buildRecentAndAllTab(
    BuildContext context, {
    required Color tileBg,
    required Color cardBg,
    required List<MealItemSnapshot> recentItems,
    required List<FoodCatalogItem> allFoods,
  }) {
    final filteredRecent = recentItems
        .where((i) => _matchesQuery(i.name, const []))
        .toList();
    final recentIds = filteredRecent.map((e) => e.foodId).toSet();
    final filteredCatalog = allFoods
        .where(
          (f) => !recentIds.contains(f.id) && _matchesQuery(f.name, f.alternateNames),
        )
        .toList()
      ..sort((a, b) {
        final aHas =
            (a.photoMode == 'custom' && a.photo != null) ||
            (a.photoMode != 'hidden' && findFoodPhoto(a.id, a.name) != null);
        final bHas =
            (b.photoMode == 'custom' && b.photo != null) ||
            (b.photoMode != 'hidden' && findFoodPhoto(b.id, b.name) != null);
        if (aHas != bHas) return aHas ? -1 : 1;
        return 0;
      });
    final sortedOnlineProducts = [..._onlineProducts]
      ..sort((a, b) {
        final aHas = a.imageUrl != null && a.imageUrl!.isNotEmpty;
        final bHas = b.imageUrl != null && b.imageUrl!.isNotEmpty;
        if (aHas != bHas) return aHas ? -1 : 1;
        return 0;
      });
    final catalogIds = {
      ...recentIds,
      for (final f in filteredCatalog) f.id,
    };
    final extraUsdaFoods = _onlineUsdaFoods
        .where((f) => !catalogIds.contains(f.id))
        .toList(growable: false);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildQuickScanRow(tileBg),
                const SizedBox(height: 16),
                for (final item in filteredRecent) ...[
                  _WaoFoodRowCard(
                    cardBg: cardBg,
                    foodId: item.foodId,
                    name: item.name,
                    subtitle:
                        'Khẩu phần · ${foodNumber(item.grams > 0 ? item.grams : (item.quantityValue ?? 100))} ${item.quantityUnit} · ${foodNumber(item.nutrition.kcal)} kcal',
                    proteinG: item.nutrition.proteinG,
                    carbsG: item.nutrition.carbsG,
                    fatG: item.nutrition.fatG,
                    onTap: () => _openSnapshotDetail(item),
                    onQuickAdd: () => _saveSnapshot(item),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
        if (filteredCatalog.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.builder(
              itemCount: filteredCatalog.length,
              itemBuilder: (context, index) {
                final food = filteredCatalog[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _WaoFoodRowCard(
                    cardBg: cardBg,
                    foodId: food.id,
                    name: food.name,
                    subtitle: _catalogSubtitle(food),
                    proteinG: _servingNutrition(food).proteinG,
                    carbsG: _servingNutrition(food).carbsG,
                    fatG: _servingNutrition(food).fatG,
                    onTap: () => _openFoodDetail(food),
                    onQuickAdd: () => _quickAddFood(food),
                  ),
                );
              },
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_query.trim().length >= 2 &&
                    (_onlineSearching ||
                        sortedOnlineProducts.isNotEmpty ||
                        extraUsdaFoods.isNotEmpty)) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
                    child: Row(
                      children: [
                        Text(
                          'Kết quả từ API trực tuyến',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        if (_onlineSearching) ...[
                          const SizedBox(width: 8),
                          const SizedBox(
                            width: 13,
                            height: 13,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ],
                      ],
                    ),
                  ),
                  for (final food in extraUsdaFoods) ...[
                    _WaoFoodRowCard(
                      key: ValueKey('online-usda-${food.id}'),
                      cardBg: cardBg,
                      foodId: food.id,
                      name: food.name,
                      subtitle: _catalogSubtitle(food),
                      proteinG: _servingNutrition(food).proteinG,
                      carbsG: _servingNutrition(food).carbsG,
                      fatG: _servingNutrition(food).fatG,
                      onTap: () => _openFoodDetail(food),
                      onQuickAdd: () => _quickAddFood(food),
                    ),
                    const SizedBox(height: 12),
                  ],
                  for (final product in sortedOnlineProducts) ...[
                    _WaoFoodRowCard(
                      key: ValueKey('online-product-${product.barcode}'),
                      cardBg: cardBg,
                      foodId: 'off-${product.barcode}',
                      networkImageUrl: product.imageUrl,
                      name: product.brand != null &&
                              product.brand!.isNotEmpty &&
                              !product.name.toLowerCase().contains(
                                product.brand!.toLowerCase(),
                              )
                          ? '${product.name} (${product.brand})'
                          : product.name,
                      subtitle:
                          '100 g/ml · ${foodNumber(product.nutrition?.kcal ?? 0)} kcal · ${product.source}',
                      proteinG: product.nutrition?.proteinG ?? 0,
                      carbsG: product.nutrition?.carbsG ?? 0,
                      fatG: product.nutrition?.fatG ?? 0,
                      onTap: () => _openOnlineProductDetail(product),
                      onQuickAdd: () => _openOnlineProductDetail(product),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
                if (filteredRecent.isEmpty &&
                    filteredCatalog.isEmpty &&
                    !_onlineSearching &&
                    _onlineProducts.isEmpty &&
                    extraUsdaFoods.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Text(
                      'Không tìm thấy thực phẩm phù hợp.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCreatedByMeTab(
    BuildContext context, {
    required Color tileBg,
    required Color cardBg,
    required Color purple,
    required List<FoodCatalogItem> personalFoods,
  }) {
    final filtered = personalFoods
        .where((f) => _matchesQuery(f.name, f.alternateNames))
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        // Only "Tạo thực phẩm" — no "Tạo công thức" per user request
        _WaoSquareActionCard(
          key: const ValueKey('wao-create-food-btn'),
          background: tileBg,
          circleColor: const Color(0xFFF18374),
          icon: AppIcons.bowlFood,
          label: 'Tạo thực phẩm',
          onTap: () => openCreateCustomFoodScreen(
            context,
            logTime: _selectedTime,
            logMealType: widget.initialMealType,
          ),
        ),
        const SizedBox(height: 20),
        if (filtered.isEmpty)
          _WaoEmptyFolderState(
            purple: purple,
            title: 'Tạo mới thực phẩm',
            description:
                'Tạo mới thực phẩm của riêng mình và sử dụng trong quá trình theo dõi cân nặng một cách dễ dàng',
          )
        else
          for (final food in filtered) ...[
            _WaoFoodRowCard(
              cardBg: cardBg,
              foodId: food.id,
              name: food.name,
              subtitle: _catalogSubtitle(food),
              proteinG: _servingNutrition(food).proteinG,
              carbsG: _servingNutrition(food).carbsG,
              fatG: _servingNutrition(food).fatG,
              onTap: () => _openFoodDetail(food),
              onQuickAdd: () => _quickAddFood(food),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _buildFavoritesTab(
    BuildContext context, {
    required Color tileBg,
    required Color cardBg,
    required Color purple,
    required List<dynamic> favorites,
    required List<FoodCatalogItem> allFoods,
  }) {
    final favIds = favorites.map((e) => e.sourceId as String).toSet();
    final matched = allFoods
        .where(
          (f) => favIds.contains(f.id) && _matchesQuery(f.name, f.alternateNames),
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        _buildQuickScanRow(tileBg),
        const SizedBox(height: 20),
        if (matched.isEmpty)
          _WaoEmptyFolderState(
            purple: purple,
            title: 'Bạn chưa có mục yêu thích',
            description:
                'Để truy cập nhanh hơn trong các lần tới. Chỉ cần nhấn vào biểu tượng ♥ khi xem thông tin thực phẩm!',
          )
        else
          for (final food in matched) ...[
            _WaoFoodRowCard(
              cardBg: cardBg,
              foodId: food.id,
              name: food.name,
              subtitle: _catalogSubtitle(food),
              proteinG: _servingNutrition(food).proteinG,
              carbsG: _servingNutrition(food).carbsG,
              fatG: _servingNutrition(food).fatG,
              onTap: () => _openFoodDetail(food),
              onQuickAdd: () => _quickAddFood(food),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  NutritionTotals _servingNutrition(FoodCatalogItem food) {
    final grams = food.hasValidServing ? food.servingGrams! : 100.0;
    return food.nutritionPer100g.scale(grams / 100);
  }

  String _catalogSubtitle(FoodCatalogItem food) {
    final grams = food.hasValidServing ? food.servingGrams! : 100.0;
    final label = food.hasValidServing ? food.servingLabel! : 'Khẩu phần';
    final kcal = _servingNutrition(food).kcal;
    return '$label · ${foodNumber(grams)} g · ${foodNumber(kcal)} kcal';
  }
}

class _WaoSquareActionCard extends StatelessWidget {
  const _WaoSquareActionCard({
    required this.background,
    required this.circleColor,
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final Color background, circleColor;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: circleColor,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 22, color: const Color(0xFF141418)),
              ),
              const SizedBox(height: 10),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WaoFoodRowCard extends StatelessWidget {
  const _WaoFoodRowCard({
    super.key,
    required this.cardBg,
    required this.foodId,
    required this.name,
    required this.subtitle,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.onTap,
    required this.onQuickAdd,
    this.networkImageUrl,
  });

  final Color cardBg;
  final String foodId, name, subtitle;
  final String? networkImageUrl;
  final double proteinG, carbsG, fatG;
  final VoidCallback onTap, onQuickAdd;

  static final _macroFmt = NumberFormat('0.#', 'vi');
  static String _compactMacro(double v) =>
      '${_macroFmt.format(v.isFinite && v >= 0 ? v : 0)} g';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final b = theme.brightness;

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: networkImageUrl != null
                      ? Colors.white
                      : isDark
                      ? const Color(0xFF262438)
                      : const Color(0xFFF1F2F8),
                  borderRadius: BorderRadius.circular(14),
                ),
                clipBehavior: Clip.antiAlias,
                child: networkImageUrl != null
                    ? Padding(
                        padding: const EdgeInsets.all(3),
                        child: Image.network(
                          networkImageUrl!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => Icon(
                            AppIcons.bowlFood,
                            size: 24,
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.55),
                          ),
                        ),
                      )
                    : Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(
                            AppIcons.bowlFood,
                            size: 24,
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.55),
                          ),
                          FoodPhotoThumbnail(
                            foodId: foodId,
                            foodName: name,
                            size: 56,
                          ),
                        ],
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Icon(
                          AppIcons.circleCheck,
                          size: 15,
                          color: Color(0xFF4F8CFF),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _MiniMacro(
                          icon: AppIcons.zapFill,
                          color: JournalMacroColors.protein(b),
                          value: _compactMacro(proteinG),
                        ),
                        const SizedBox(width: 10),
                        _MiniMacro(
                          icon: AppIcons.wheatFill,
                          color: JournalMacroColors.carbs(b),
                          value: _compactMacro(carbsG),
                        ),
                        const SizedBox(width: 10),
                        _MiniMacro(
                          icon: AppIcons.dropFill,
                          color: JournalMacroColors.fat(b),
                          value: _compactMacro(fatG),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: isDark
                    ? const Color(0xFF2B2A3E)
                    : const Color(0xFFEDEDF5),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onQuickAdd,
                  child: const SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(AppIcons.plus, size: 19),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniMacro extends StatelessWidget {
  const _MiniMacro({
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
    return Flexible(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WaoEmptyFolderState extends StatelessWidget {
  const _WaoEmptyFolderState({
    required this.purple,
    required this.title,
    required this.description,
  });

  final Color purple;
  final String title, description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 84,
            height: 68,
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF222133)
                  : const Color(0xFFEAE9F5),
              borderRadius: BorderRadius.circular(18),
            ),
            alignment: Alignment.center,
            child: Icon(AppIcons.sparklesFill, size: 32, color: purple),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
