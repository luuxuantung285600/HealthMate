import '../../../core/theme/app_icons.dart';
import 'food_portion_dialog.dart';
import '../../nutrition/models/food_visibility.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/widgets/help_details.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../nutrition/data/unified_food_search_service.dart';
import '../../auth/providers/auth_providers.dart';
import '../../nutrition/models/food_catalog_search.dart';
import '../../nutrition/models/food_browse_group.dart';
import '../../nutrition/presentation/food_browse_filter.dart';
import '../../nutrition/presentation/food_search_widgets.dart';
import '../../nutrition/models/food_diet.dart';
import '../../nutrition/models/food_avoidance.dart';
import '../../nutrition/models/nutrition_models.dart';
import '../../nutrition/presentation/food_selection_card.dart';
import '../../nutrition/providers/nutrition_providers.dart';
import '../models/favorite_food.dart';
import '../providers/favorite_food_providers.dart';
import '../providers/food_library_providers.dart';
import 'food_library_screen.dart';
import 'food_nutrition_text.dart';

enum _FoodSource {
  search('Tìm món'),
  recent('Gần đây'),
  frequent('Hay dùng'),
  favorites('Yêu thích'),
  custom('Món của tôi'),
  recipes('Công thức');

  const _FoodSource(this.label);
  final String label;
}

class MealFoodSources extends ConsumerStatefulWidget {
  const MealFoodSources({
    required this.onCatalog,
    required this.onRecent,
    required this.onCustom,
    this.initialSearch = '',
    this.favoritesOnly = false,
    this.diet = FoodDietPreference.general,
    this.avoidance = const FoodAvoidance.none(),
    super.key,
  });
  final ValueChanged<FoodCatalogItem> onCatalog;
  final ValueChanged<MealItemSnapshot> onRecent;
  final VoidCallback onCustom;
  final String initialSearch;
  final bool favoritesOnly;
  final FoodDietPreference diet;
  final FoodAvoidance avoidance;
  @override
  ConsumerState<MealFoodSources> createState() => _MealFoodSourcesState();
}

class _MealFoodSourcesState extends ConsumerState<MealFoodSources> {
  _FoodSource _source = _FoodSource.search;
  FoodBrowseGroup _browseGroup = FoodBrowseGroup.all;
  late final TextEditingController _query;
  int _visible = 12;
  int _favoriteLimit = 40;
  bool _initialResolved = false;

  // Unified search state
  List<FoodSearchResult> _searchResults = [];
  bool _isSearching = false;
  String? _searchError;
  Timer? _searchDebounce;
  int _searchGeneration = 0;
  FoodSearchRequest? _searchRequest;
  FoodSearchRequest? _detailRequest;
  String? _pendingDetailId;
  bool _visibleToUser = true;

  void _cancelWork() {
    _searchDebounce?.cancel();
    _searchGeneration++;
    _searchRequest?.cancel();
    _searchRequest?.finish();
    _searchRequest = null;
    _detailRequest?.cancel();
    _detailRequest?.finish();
    _detailRequest = null;
    _pendingDetailId = null;
    _isSearching = false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (_visibleToUser && !visible) _cancelWork();
    final resumed = !_visibleToUser && visible;
    _visibleToUser = visible;
    if (resumed &&
        _source == _FoodSource.search &&
        _query.text.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _visibleToUser) _performUnifiedSearch();
      });
    }
  }

  bool _current(int generation, String query, String? uid) =>
      mounted &&
      _visibleToUser &&
      _source == _FoodSource.search &&
      generation == _searchGeneration &&
      _query.text.trim() == query &&
      ref.read(authSessionProvider).value?.uid == uid;

  bool _allows(FoodCatalogItem food) =>
      widget.diet.allows(food) &&
      widget.avoidance.allows(food) &&
      (ref.read(foodVisibilityProvider).value?.allows(food) ?? true);

  List<FoodCatalogItem> get _eligibleCatalog =>
      (ref.read(foodCatalogProvider).value ?? const <FoodCatalogItem>[])
          .where(_allowsSearchFood)
          .toList()
        ..sort(_browseGroup.compare);

  bool _allowsSearchFood(FoodCatalogItem food) =>
      _allows(food) && _browseGroup.allows(food);

  @override
  void didUpdateWidget(covariant MealFoodSources oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.diet != widget.diet ||
        oldWidget.avoidance.label != widget.avoidance.label) {
      _visible = 12;
      _onSearchChanged();
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.favoritesOnly) {
      _source = _FoodSource.favorites;
      _initialResolved = true;
    }
    _query = TextEditingController(text: widget.initialSearch);
    _query.addListener(_onSearchChanged);
    if (widget.initialSearch.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _performUnifiedSearch();
      });
    }
  }

  @override
  void dispose() {
    _cancelWork();
    _query.removeListener(_onSearchChanged);
    _query.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _cancelWork();
    if (!mounted || !_visibleToUser) return;
    if (_source != _FoodSource.search) {
      setState(() {});
      return;
    }
    final query = _query.text.trim();
    setState(() {
      _searchResults = searchFoodCatalog(_eligibleCatalog, query)
          .map(
            (food) => FoodSearchResult(
              food: food,
              source: FoodResultSource.firestore,
            ),
          )
          .toList();
      _isSearching = query.isNotEmpty;
      _searchError = null;
    });
    if (query.isEmpty) return;
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted && _source == _FoodSource.search) _performUnifiedSearch();
    });
  }

  Future<void> _performUnifiedSearch() async {
    _cancelWork();
    if (!mounted || !_visibleToUser || _source != _FoodSource.search) return;
    final query = _query.text.trim();
    final generation = _searchGeneration;
    final uid = ref.read(authSessionProvider).value?.uid;
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _searchError = null;
      });
      return;
    }
    final request = FoodSearchRequest();
    _searchRequest = request;
    void apply(FoodSearchOutcome outcome) {
      if (!_current(generation, query, uid)) return;
      setState(() {
        _searchResults = outcome.results
            .where((result) => _allowsSearchFood(result.food))
            .toList();
        _isSearching = outcome.isLoading;
        _searchError = outcome.message;
      });
    }

    setState(() {
      _isSearching = true;
      _searchError = null;
    });
    try {
      final outcome = await ref
          .read(unifiedFoodSearchProvider)
          .search(
            query: query,
            firestoreCatalog: _eligibleCatalog,
            limit: 50,
            request: request,
            onProgress: apply,
            matches: _allowsSearchFood,
          );
      apply(outcome);
      if (_current(generation, query, uid)) setState(() => _visible = 12);
    } on FoodSearchFailure catch (failure) {
      if (_current(generation, query, uid) &&
          failure.kind != FoodSearchFailureKind.cancelled) {
        setState(() {
          _searchError = failure.message;
          _isSearching = false;
        });
      }
    } catch (_) {
      if (_current(generation, query, uid)) {
        setState(() {
          _searchError =
              'Chưa tìm thêm được món. Bạn có thể dùng kết quả hiện có hoặc thử lại.';
          _isSearching = false;
        });
      }
    } finally {
      request.finish();
      if (identical(_searchRequest, request)) _searchRequest = null;
    }
  }

  Future<void> _selectResult(FoodSearchResult result) async {
    if (_pendingDetailId != null) return;
    if (!result.requiresDetail) {
      if (result.food.hasNutritionData && _allowsSearchFood(result.food)) {
        widget.onCatalog(result.food);
      }
      return;
    }
    final generation = _searchGeneration;
    final query = _query.text.trim();
    final uid = ref.read(authSessionProvider).value?.uid;
    final request = FoodSearchRequest();
    _detailRequest = request;
    setState(() {
      _pendingDetailId = result.food.id;
      _searchError = null;
    });
    try {
      final outcome = await ref
          .read(unifiedFoodSearchProvider)
          .resolveResult(result, request: request);
      if (!_current(generation, query, uid)) return;
      final food = outcome.food;
      if (!food.hasNutritionData || !_allowsSearchFood(food)) {
        setState(
          () => _searchError =
              'Món chưa phù hợp bộ lọc hoặc chưa đủ dữ liệu. Hãy chọn món khác.',
        );
        return;
      }
      setState(() {
        _searchResults = _searchResults
            .map(
              (entry) => entry.food.id == food.id
                  ? FoodSearchResult(food: food, source: result.source)
                  : entry,
            )
            .toList();
        if (outcome.cacheWarning) {
          _searchError = 'Đã tải món nhưng chưa lưu được vào bộ nhớ trên máy.';
        }
      });
      widget.onCatalog(food);
    } on FoodSearchFailure catch (failure) {
      if (_current(generation, query, uid) &&
          failure.kind != FoodSearchFailureKind.cancelled) {
        setState(() => _searchError = failure.message);
      }
    } catch (_) {
      if (_current(generation, query, uid)) {
        setState(
          () => _searchError =
              'Chưa tải được dinh dưỡng món. Hãy chọn lại để thử.',
        );
      }
    } finally {
      request.finish();
      if (identical(_detailRequest, request)) {
        _detailRequest = null;
        if (mounted) setState(() => _pendingDetailId = null);
      }
    }
  }

  Future<void> _favorite(
    String sourceId,
    bool selected, {
    FoodSourceKind kind = FoodSourceKind.catalog,
  }) async {
    final saved = await ref
        .read(favoriteFoodControllerProvider.notifier)
        .setFavorite(sourceId, selected, sourceKind: kind);
    if (!mounted || !saved) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          selected ? 'Đã lưu món vào yêu thích.' : 'Đã bỏ yêu thích.',
        ),
      ),
    );
  }

  bool _matches(String name) {
    // Apply the same Vietnamese normalization to every food source.
    final normalized = normalizeFoodSearch(name);
    final queryNormalized = normalizeFoodSearch(_query.text);
    return normalized.contains(queryNormalized);
  }

  Widget _retry(String text, VoidCallback retry) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(text),
      TextButton(onPressed: retry, child: const Text('Thử tải lại nguồn món')),
    ],
  );

  Widget _catalogTile(
    FoodCatalogItem food, {
    bool removable = false,
    FoodResultSource? source,
    FoodSearchResult? result,
  }) {
    final busy = ref.watch(favoriteFoodControllerProvider).isLoading;
    final allowed = _allows(food);
    final needsDetail = result?.requiresDetail == true;
    final selecting = _pendingDetailId == food.id;
    final canChoose =
        allowed &&
        _pendingDetailId == null &&
        (food.hasNutritionData || needsDetail);
    void choose() {
      if (result != null) {
        _selectResult(result);
      } else {
        widget.onCatalog(food);
      }
    }

    return FoodSelectionCard(
      key: ValueKey('${removable ? 'favorite' : 'catalog'}-food-${food.id}'),
      foodId: food.id,
      name: food.name,
      quantityLabel: '100 g',
      isEstimated: food.isEstimated,
      onSelect: canChoose ? choose : null,
      nutrition: allowed && !needsDetail && food.hasNutritionData
          ? food.nutritionPer100g
          : null,
      textOnlySummary: allowed && !needsDetail && food.hasNutritionData
          ? '${food.nutritionPer100g.kcal.toStringAsFixed(0)} kcal / 100 g${food.isEstimated ? ' · Ước tính' : ''}${source == FoodResultSource.usdaApi ? ' · USDA' : ''}'
          : null,
      status: !allowed
          ? 'Không phù hợp bộ lọc chế độ ăn/thực phẩm cần tránh hoặc chưa rõ thành phần.'
          : needsDetail
          ? (selecting
                ? 'Đang tải dinh dưỡng USDA…'
                : 'USDA · Chọn để tải dinh dưỡng')
          : !food.hasNutritionData
          ? 'Món thiếu dữ liệu dinh dưỡng; chưa thể thêm vào bữa.'
          : source == FoodResultSource.usdaApi
          ? 'USDA'
          : null,
      actions: [
        IconButton(
          key: ValueKey('${removable ? 'remove' : 'save'}-favorite-${food.id}'),
          onPressed: busy || needsDetail
              ? null
              : () => _favorite(food.id, !removable),
          tooltip: removable
              ? 'Bỏ yêu thích ${food.name}'
              : 'Lưu yêu thích ${food.name}',
          icon: Icon(
            removable ? AppIcons.bookmarkMinus : AppIcons.bookmarkPlus,
          ),
        ),
        IconButton.filledTonal(
          onPressed: canChoose ? choose : null,
          tooltip: 'Thêm ${food.name}',
          icon: selecting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(AppIcons.plus),
        ),
      ],
    );
  }

  Widget _search() {
    // Show loading indicator
    if (_isSearching && _searchResults.isEmpty) {
      return const Column(
        children: [
          LinearProgressIndicator(),
          SizedBox(height: 8),
          Text('Đang tìm kiếm từ nhiều nguồn...'),
        ],
      );
    }

    // Show error if any
    if (_searchError != null && _searchResults.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_searchError!),
          TextButton(
            onPressed: _performUnifiedSearch,
            child: const Text('Thử lại'),
          ),
        ],
      );
    }

    // Browse the actual catalog immediately; typing is optional.
    if (_query.text.trim().isEmpty) {
      final catalog = ref.watch(foodCatalogProvider);
      return catalog.when(
        skipLoadingOnRefresh: false,
        skipLoadingOnReload: false,
        loading: () => const LinearProgressIndicator(),
        error: (_, _) => _retry(
          'Chưa tải được danh mục món.',
          () => ref.invalidate(foodCatalogProvider),
        ),
        data: (foods) {
          final eligible = foods.where(_allowsSearchFood).toList()
            ..sort(_browseGroup.compare);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _browseGroup.guidance,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              if (eligible.isEmpty)
                Text(
                  foods.isEmpty
                      ? 'Chưa có món trong danh mục. Bạn có thể nhập món riêng.'
                      : 'Chưa có món phù hợp bộ lọc. Bạn có thể đổi chế độ ăn hoặc nhập món riêng.',
                ),
              FoodSearchResultsSummary(
                visibleCount: _visible,
                totalCount: eligible.length,
              ),
              for (final food in eligible.take(_visible)) _catalogTile(food),
              if (eligible.length > _visible)
                TextButton.icon(
                  key: const ValueKey('more-catalog-foods'),
                  onPressed: () => setState(() => _visible += 12),
                  icon: const Icon(AppIcons.chevronDown),
                  label: const Text('Xem thêm món'),
                ),
            ],
          );
        },
      );
    }
    // Show search results with badges
    if (_searchResults.isEmpty) {
      return const Column(
        children: [
          Icon(AppIcons.searchX, size: 48, color: Colors.grey),
          SizedBox(height: 8),
          Text('Không tìm thấy món phù hợp'),
          Text(
            'Thử từ khóa khác hoặc nhập món ngoài danh mục',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isSearching) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
          const Text('Đang tìm thêm món…'),
        ],
        if (_searchError != null) ...[
          Text(_searchError!),
          TextButton(
            onPressed: _performUnifiedSearch,
            child: const Text('Thử lại'),
          ),
        ],
        FoodSearchResultsSummary(
          visibleCount: _visible,
          totalCount: _searchResults.length,
        ),
        const SizedBox(height: 8),
        for (final result in _searchResults.take(_visible))
          _catalogTile(result.food, source: result.source, result: result),
        if (_searchResults.length > _visible)
          TextButton.icon(
            key: const ValueKey('more-catalog-foods'),
            onPressed: () => setState(() => _visible += 12),
            icon: const Icon(AppIcons.chevronDown),
            label: Text('Xem thêm ${_searchResults.length - _visible} món'),
          ),
      ],
    );
  }

  Widget _recent({bool frequent = false}) {
    final state = ref.watch(recentMealsProvider);
    if (state.isLoading) return const LinearProgressIndicator();
    if (state.hasError) {
      return _retry(
        'Chưa tải được món gần đây; không coi lỗi là chưa có dữ liệu.',
        () => ref.invalidate(recentMealsProvider),
      );
    }
    final page = state.value!;
    final ranked = frequentMealItems(page.meals);
    final items =
        (frequent ? ranked.map((r) => r.item) : recentMealItems(page.meals))
            .where((item) => _matches(item.name))
            .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (frequent)
          Text(
            'Tần suất trong ${page.meals.length} bản ghi gần nhất (tối đa 20), không phải toàn bộ lịch sử.',
          ),
        if (page.fromCache)
          const Text('Dữ liệu trên thiết bị; đang chờ đồng bộ với máy chủ.'),
        if (items.isEmpty)
          Text(
            page.fromCache
                ? 'Chưa xác nhận được món gần đây từ máy chủ.'
                : 'Chưa có món gần đây phù hợp. Ghi một bữa để dùng lại món ở đây.',
          ),
        for (final item in items)
          FoodSelectionCard(
            key: ValueKey('recent-food-${item.foodId}'),
            foodId: item.foodId,
            name: item.name,
            quantityLabel: snapshotQuantityLabel(item),
            isEstimated: item.isEstimated,
            onSelect: item.hasNutritionData
                ? () async {
                    final quantity = await askSnapshotQuantity(context, item);
                    if (quantity == null || !mounted) return;
                    widget.onRecent(item.withQuantity(quantity));
                  }
                : null,
            nutrition: item.hasNutritionData ? item.nutrition : null,
            textOnlySummary: item.hasNutritionData
                ? '${snapshotQuantityLabel(item)} · ${item.nutrition.kcal.toStringAsFixed(0)} kcal${item.isEstimated ? ' · Ước tính' : ''}${item.nutrition.hasCompleteMacros ? '' : ' · Chưa đủ ba chất'}${frequent ? ' · ${ranked.singleWhere((r) => identical(r.item, item)).count} bản ghi' : ''}'
                : null,
            status: !item.hasNutritionData
                ? 'Snapshot thiếu dữ liệu dinh dưỡng; hãy chọn lại từ nguồn bạn xác nhận.'
                : frequent
                ? '${ranked.singleWhere((r) => identical(r.item, item)).count} bản ghi'
                : null,
            actions: [
              IconButton.filledTonal(
                tooltip: 'Dùng lại ${item.name}',
                onPressed: item.hasNutritionData
                    ? () => widget.onRecent(item)
                    : null,
                icon: const Icon(AppIcons.plus),
              ),
            ],
          ),
      ],
    );
  }

  Widget _favorites() {
    final state = ref.watch(favoriteFoodsProvider(_favoriteLimit));
    final catalog =
        state.value?.items.any(
              (item) => item.sourceKind == FoodSourceKind.catalog,
            ) ==
            true
        ? ref.watch(foodCatalogProvider)
        : const AsyncData<List<FoodCatalogItem>>([]);
    if (state.isLoading) return const LinearProgressIndicator();
    if (state.hasError) {
      return _retry(
        'Chưa tải được yêu thích; không coi lỗi là danh sách rỗng.',
        () => ref.invalidate(favoriteFoodsProvider(_favoriteLimit)),
      );
    }
    final page = state.value!;
    final busy = ref.watch(favoriteFoodControllerProvider).isLoading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (page.fromCache)
          const Text('Dữ liệu trên thiết bị; đang chờ đồng bộ với máy chủ.'),
        if (catalog.isLoading) const LinearProgressIndicator(),
        if (catalog.hasError)
          _retry(
            'Chưa tải được nguồn món. Bạn có thể bỏ yêu thích nhưng chưa thể thêm món này vào bữa.',
            () => ref.invalidate(foodCatalogProvider),
          ),
        if (page.items.isEmpty)
          Text(
            page.fromCache
                ? 'Chưa xác nhận được yêu thích từ máy chủ.'
                : 'Chưa có yêu thích. Chọn Lưu yêu thích bên cạnh món trong Tìm món.',
          ),
        for (final favorite in page.items)
          Builder(
            builder: (_) {
              final food = (!catalog.isLoading && !catalog.hasError)
                  ? catalog.value
                        ?.where((food) => food.id == favorite.sourceId)
                        .firstOrNull
                  : null;
              if (favorite.sourceKind != FoodSourceKind.catalog) {
                return PrivateFavoriteTile(
                  favorite: favorite,
                  onChoose: widget.onCatalog,
                  onRemove: () => _favorite(
                    favorite.sourceId,
                    false,
                    kind: favorite.sourceKind,
                  ),
                  query: _query.text,
                );
              }
              if (food != null) {
                return _matches(food.name)
                    ? _catalogTile(food, removable: true)
                    : const SizedBox.shrink();
              }
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  catalog.isLoading || catalog.hasError
                      ? 'Chưa xác định được món: ${favorite.sourceId}'
                      : 'Món không còn khả dụng: ${favorite.sourceId}',
                ),
                subtitle: const Text(
                  'Chưa thể thêm món này vào bữa. Bạn có thể bỏ yêu thích.',
                ),
                trailing: IconButton(
                  key: ValueKey('remove-favorite-${favorite.sourceId}'),
                  onPressed: busy
                      ? null
                      : () => _favorite(favorite.sourceId, false),
                  tooltip: 'Bỏ yêu thích',
                  icon: const Icon(AppIcons.bookmarkMinus),
                ),
              );
            },
          ),
        if (page.items.length == _favoriteLimit)
          TextButton(
            key: const ValueKey('more-favorites'),
            onPressed: () => setState(() => _favoriteLimit += 40),
            child: const Text('Xem thêm yêu thích'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(foodVisibilityProvider);
    ref.listen(foodVisibilityProvider, (previous, next) {
      final before = previous?.value ?? const FoodVisibility();
      if (next.value == null || next.value!.sameAs(before)) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onSearchChanged();
      });
    });
    ref.listen(authSessionProvider.select((session) => session.value?.uid), (
      previous,
      next,
    ) {
      if (previous != next) {
        _cancelWork();
        setState(() {
          _searchResults = [];
          _searchError = null;
        });
      }
    });
    if (_source == _FoodSource.search) {
      ref.listen(foodCatalogProvider, (previous, next) {
        if (next.hasValue &&
            !identical(previous?.value, next.value) &&
            _source == _FoodSource.search &&
            _query.text.trim().isNotEmpty) {
          _onSearchChanged();
        }
      });
      ref.watch(foodCatalogProvider);
    }
    if (!_initialResolved && widget.initialSearch.isEmpty) {
      final recent = ref.watch(recentMealsProvider);
      if (recent.hasValue && !recent.isLoading && !recent.hasError) {
        _source = recent.value!.meals.isEmpty
            ? _FoodSource.search
            : _FoodSource.recent;
        _initialResolved = true;
      } else if (recent.hasError) {
        _initialResolved = true;
      }
    }
    final action = ref.watch(favoriteFoodControllerProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FoodSearchField(
          controller: _query,
          onChanged: (_) => setState(() => _visible = 12),
          onSearch: _source == _FoodSource.search
              ? _performUnifiedSearch
              : null,
          labelText: 'Tìm thực phẩm',
          hintText: 'Món ăn, trái cây, đồ uống…',
        ),
        const SizedBox(height: 12),
        if (!widget.favoritesOnly)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              spacing: 8,
              children: [
                for (final source in _FoodSource.values)
                  ChoiceChip(
                    key: ValueKey('food-source-${source.name}'),
                    label: Text(source.label),
                    selected: _source == source,
                    onSelected: (_) => setState(() {
                      _cancelWork();
                      _initialResolved = true;
                      _source = source;
                      _visible = 12;
                      _query.clear();
                    }),
                  ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('add-custom-food'),
            onPressed: widget.onCustom,
            icon: const Icon(AppIcons.notebookPen),
            label: const Text('Tự nhập món'),
          ),
        ),
        if (_source == _FoodSource.search) ...[
          FoodBrowseFilter(
            value: _browseGroup,
            onChanged: (group) {
              if (_browseGroup == group) return;
              setState(() {
                _browseGroup = group;
                _visible = 12;
              });
              _onSearchChanged();
            },
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 4),
        if ((widget.diet != FoodDietPreference.general ||
                widget.avoidance.isActive) &&
            _source != _FoodSource.search)
          const HelpDetails(
            title: 'Lưu ý thành phần',
            children: [
              Text(
                'Món riêng và món từ lịch sử có thể chưa rõ thành phần. Kiểm tra nhãn thực tế trước khi chọn.',
              ),
            ],
          ),
        if (action.isLoading) ...[
          const LinearProgressIndicator(),
          const Text('Đang lưu yêu thích…'),
        ],
        if (action.error case final FavoriteFoodFailure error)
          Text(
            error.message,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        switch (_source) {
          _FoodSource.search => _search(),
          _FoodSource.recent => _recent(),
          _FoodSource.frequent => _recent(frequent: true),
          _FoodSource.favorites => _favorites(),
          _FoodSource.custom => LibraryFoodList(
            key: const ValueKey('source-custom'),
            kind: FoodSourceKind.custom,
            query: _query.text,
            onChoose: widget.onCatalog,
          ),
          _FoodSource.recipes => LibraryFoodList(
            key: const ValueKey('source-recipes'),
            kind: FoodSourceKind.recipe,
            query: _query.text,
            onChoose: widget.onCatalog,
          ),
        },
      ],
    );
  }
}

class PrivateFavoriteTile extends ConsumerWidget {
  const PrivateFavoriteTile({
    required this.favorite,
    required this.onChoose,
    required this.onRemove,
    required this.query,
    super.key,
  });
  final FavoriteFood favorite;
  final ValueChanged<FoodCatalogItem> onChoose;
  final VoidCallback onRemove;
  final String query;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (kind: favorite.sourceKind, id: favorite.sourceId);
    final state = ref.watch(libraryEntryProvider(key));
    final busy = ref.watch(favoriteFoodControllerProvider).isLoading;
    final entry = state.value;
    if (entry != null &&
        !state.isLoading &&
        !state.hasError &&
        searchFoodCatalog([entry.asFood()], query).isEmpty) {
      return const SizedBox.shrink();
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.isLoading)
              const LinearProgressIndicator()
            else if (state.hasError) ...[
              const Text(
                'Chưa tải được nguồn yêu thích. Không coi lỗi là món đã bị xóa.',
              ),
              TextButton(
                onPressed: () => ref.invalidate(libraryEntryProvider(key)),
                child: const Text('Thử tải lại nguồn yêu thích'),
              ),
            ] else if (entry == null)
              Text('Món không còn khả dụng: ${favorite.sourceId}')
            else ...[
              Text(entry.name),
              Text(
                '${nutritionLabel(entry.asFood().nutritionPer100g)} /100 g · Ước tính',
              ),
              TextButton.icon(
                key: ValueKey('choose-favorite-${favorite.id}'),
                onPressed: () => onChoose(entry.asFood()),
                icon: const Icon(AppIcons.plus),
                label: const Text('Thêm vào bữa'),
              ),
            ],
            TextButton(
              key: ValueKey('remove-favorite-${favorite.id}'),
              onPressed: busy ? null : onRemove,
              child: const Text('Bỏ yêu thích'),
            ),
          ],
        ),
      ),
    );
  }
}
