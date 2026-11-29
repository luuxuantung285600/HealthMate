import '../../../core/utils/local_date_key.dart';
import '../../nutrition/models/food_avoidance.dart';
import '../../nutrition/models/food_diet.dart';
import '../../nutrition/models/nutrition_models.dart';
import '../../nutrition_targets/models/nutrition_target.dart';
import '../../profile/models/health_goal.dart';
import 'wellness_models.dart';

class MealPlanPreferences {
  const MealPlanPreferences({
    this.macroMode = 'balanced',
    this.eatingStyle = 'flexible',
    this.cookingMode = 'fresh_each',
    this.prepTime = 'quick',
    this.budgetTier = 'standard',
    this.allergies = const {},
    this.preferredProteins = const {},
    this.selectedMeals = const {
      MealType.breakfast,
      MealType.lunch,
      MealType.dinner,
      MealType.snack,
    },
    this.daysCount = 7,
  });

  final String macroMode; // 'low_carb_high_protein', 'balanced', 'keto'
  final String eatingStyle; // 'traditional', 'flexible'
  final String cookingMode; // 'cook_once', 'remix', 'fresh_each'
  final String prepTime; // 'quick', 'medium', 'elaborate'
  final String budgetTier; // 'budget', 'standard', 'premium'
  final Set<String> allergies;
  final Set<String> preferredProteins;
  final Set<MealType> selectedMeals;
  final int daysCount;
}

class MealPlanSuggestion {
  const MealPlanSuggestion(this.drafts, this.summaries);
  final List<MealDraft> drafts;
  final List<MealPlanDaySummary> summaries;
}

class MealPlanDaySummary {
  const MealPlanDaySummary(this.date, this.targetKcal, this.plannedKcal);
  final DateTime date;
  final double? targetKcal;
  final double plannedKcal;
  bool get outsideTarget =>
      targetKcal != null &&
      (plannedKcal - targetKcal!).abs() > targetKcal! * .05;
}

/// Goal-tailored strategy for the 5 HealthMate user goals.
class GoalMealStrategy {
  const GoalMealStrategy({
    required this.goal,
    required this.title,
    required this.badge,
    required this.summary,
    required this.shares,
  });

  final HealthGoal? goal;
  final String title;
  final String badge;
  final String summary;
  final Map<MealType, double> shares;

  static GoalMealStrategy forGoal(HealthGoal? goal) => switch (goal) {
    HealthGoal.loseWeight => const GoalMealStrategy(
      goal: HealthGoal.loseWeight,
      title: 'Thực đơn 7 ngày · Giảm cân',
      badge: 'Ít calo · Giàu đạm & xơ',
      summary:
          'Ưu tiên món mật độ năng lượng vừa phải, giàu đạm & chất xơ giúp no lâu và bám sát mức thâm hụt calo.',
      shares: {
        MealType.breakfast: .26,
        MealType.lunch: .36,
        MealType.dinner: .26,
        MealType.snack: .12,
      },
    ),
    HealthGoal.gainWeightOrMuscle => const GoalMealStrategy(
      goal: HealthGoal.gainWeightOrMuscle,
      title: 'Thực đơn 7 ngày · Tăng cân',
      badge: 'Giàu năng lượng · Đủ bữa phụ',
      summary:
          'Ưu tiên món ăn giàu năng lượng và bổ sung bữa phụ dinh dưỡng để đạt mức thặng dư calo dễ dàng.',
      shares: {
        MealType.breakfast: .23,
        MealType.lunch: .33,
        MealType.dinner: .28,
        MealType.snack: .16,
      },
    ),
    HealthGoal.gainMuscle => const GoalMealStrategy(
      goal: HealthGoal.gainMuscle,
      title: 'Thực đơn 7 ngày · Tăng cơ',
      badge: 'Đạm cao · Phục hồi cơ bắp',
      summary:
          'Ưu tiên các món tỷ lệ chất đạm cao trên mỗi 100 kcal ở cả bữa chính lẫn bữa phụ để hỗ trợ tăng cơ.',
      shares: {
        MealType.breakfast: .24,
        MealType.lunch: .34,
        MealType.dinner: .30,
        MealType.snack: .12,
      },
    ),
    HealthGoal.maintainWeight => const GoalMealStrategy(
      goal: HealthGoal.maintainWeight,
      title: 'Thực đơn 7 ngày · Duy trì',
      badge: 'Cân bằng 3 nhóm chất',
      summary:
          'Cân đối đạm · đường bột · chất béo và đa dạng món Việt qua 7 ngày để giữ cân nặng ổn định.',
      shares: {
        MealType.breakfast: .25,
        MealType.lunch: .35,
        MealType.dinner: .30,
        MealType.snack: .10,
      },
    ),
    HealthGoal.healthierHabits => const GoalMealStrategy(
      goal: HealthGoal.healthierHabits,
      title: 'Thực đơn 7 ngày · Sống khỏe',
      badge: 'Giàu chất xơ · Đều bữa',
      summary:
          'Ưu tiên thực phẩm tự nhiên giàu chất xơ, trái cây và sữa chua để xây dựng nhịp ăn uống lành mạnh.',
      shares: {
        MealType.breakfast: .25,
        MealType.lunch: .35,
        MealType.dinner: .30,
        MealType.snack: .10,
      },
    ),
    null => const GoalMealStrategy(
      goal: null,
      title: 'Thực đơn 7 ngày gợi ý',
      badge: 'Cân bằng dinh dưỡng',
      summary:
          'Đề xuất món Việt phù hợp mục tiêu calo của bạn; chỉ bữa bạn xác nhận ăn mới ghi vào nhật ký.',
      shares: {
        MealType.breakfast: .25,
        MealType.lunch: .35,
        MealType.dinner: .30,
        MealType.snack: .10,
      },
    ),
  };

  /// Higher score means better fit for [goal].
  double scoreFood(FoodCatalogItem food) {
    final n = food.nutritionPer100g;
    final kcal = n.kcal <= 0 ? 1.0 : n.kcal;
    final proteinPer100Kcal = n.proteinG / kcal * 100;
    final fiberPer100Kcal = n.fiberKnown ? (n.fiberG / kcal * 100) : 0.0;
    final servingKcal = food.servingGrams == null
        ? kcal
        : food.forGrams(food.servingGrams!).kcal;
    return switch (goal) {
      HealthGoal.loseWeight =>
        proteinPer100Kcal * 2.4 + fiberPer100Kcal * 2.0 - (kcal / 120.0),
      HealthGoal.gainWeightOrMuscle =>
        (servingKcal / 140.0) + (kcal / 90.0) + proteinPer100Kcal * 0.6,
      HealthGoal.gainMuscle =>
        proteinPer100Kcal * 4.2 + fiberPer100Kcal * 0.5 - (n.fatG / kcal * 20),
      HealthGoal.maintainWeight =>
        proteinPer100Kcal * 1.2 + fiberPer100Kcal * 1.0,
      HealthGoal.healthierHabits =>
        fiberPer100Kcal * 3.0 + proteinPer100Kcal * 1.4 - (n.fatG / kcal * 25),
      null => 0.0,
    };
  }
}

List<FoodCatalogItem> _eligibleMains(
  List<FoodCatalogItem> catalog,
  FoodDietPreference diet,
  FoodAvoidance avoidance,
  HealthGoal? goal,
) {
  final mains = catalog
      .where(
        (f) =>
            f.id.startsWith('vn-') &&
            f.hasNutritionData &&
            f.hasValidServing &&
            diet.allows(f) &&
            avoidance.allows(f) &&
            f.forGrams(f.servingGrams!).kcal >= 60,
      )
      .toList();
  if (goal != null) {
    final strategy = GoalMealStrategy.forGoal(goal);
    mains.sort((a, b) => strategy.scoreFood(b).compareTo(strategy.scoreFood(a)));
  }
  return mains;
}

List<FoodCatalogItem> _eligibleSides(
  List<FoodCatalogItem> catalog,
  FoodDietPreference diet,
  FoodAvoidance avoidance,
  HealthGoal? goal,
) {
  final sides = catalog
      .where(
        (f) =>
            (f.category == 'Trái cây' ||
                f.category == 'Hạt và đậu' ||
                f.name.toLowerCase().startsWith('sữa chua')) &&
            (!f.id.startsWith('usda-') ||
                (f.category == 'Trái cây' &&
                    RegExp(
                      r'^(Apples|Bananas|Pears|Grapes|Oranges|Mangos|Papayas|Strawberries|Melons|Peaches|Plums|Pineapple|Tangerines|Kiwifruit),.*\braw\b',
                      caseSensitive: false,
                    ).hasMatch(f.originalName ?? ''))) &&
            !f.id.startsWith('vn-') &&
            f.hasNutritionData &&
            f.hasValidServing &&
            diet.allows(f) &&
            avoidance.allows(f) &&
            !RegExp('khô|bột').hasMatch(f.name.toLowerCase()) &&
            f.forGrams(f.servingGrams!).kcal >= 40,
      )
      .toList();
  if (goal != null) {
    final strategy = GoalMealStrategy.forGoal(goal);
    sides.sort((a, b) => strategy.scoreFood(b).compareTo(strategy.scoreFood(a)));
  }
  return sides.take(30).toList();
}

/// Bounded portion fitting against confirmed targets; no medical optimization.
MealPlanSuggestion suggestMealPlan({
  required DateTime start,
  required List<FoodCatalogItem> catalog,
  required List<PlannedMeal> existing,
  required List<NutritionTarget> targets,
  FoodDietPreference diet = FoodDietPreference.general,
  FoodAvoidance avoidance = const FoodAvoidance.none(),
  HealthGoal? goal,
  MealPlanPreferences? preferences,
}) {
  final mergedAvoidance = preferences != null && preferences.allergies.isNotEmpty
      ? FoodAvoidance.fromText(
          [
            ...avoidance.terms,
            ...preferences.allergies,
          ].join(', '),
        )
      : avoidance;
  final mains = _eligibleMains(catalog, diet, mergedAvoidance, goal);
  if (mains.isEmpty) {
    throw const FormatException(
      'Chưa đủ món có thành phần/khẩu phần phù hợp để gợi ý.',
    );
  }
  final sides = _eligibleSides(catalog, diet, mergedAvoidance, goal);
  final drafts = <MealDraft>[];
  final summaries = <MealPlanDaySummary>[];
  final shares = GoalMealStrategy.forGoal(goal).shares;
  final usedMainIds = <String>{};
  final daysCount = (preferences?.daysCount ?? 7).clamp(1, 7);
  final activeMeals = preferences != null && preferences.selectedMeals.isNotEmpty
      ? preferences.selectedMeals
      : shares.keys.toSet();

  // Score adjustment for AI wizard preferences (macro mode, eating style, protein sources)
  double preferenceScore(FoodCatalogItem f) {
    if (preferences == null) return 0;
    var bonus = 0.0;
    final n = f.nutritionPer100g;
    final kcal = n.kcal <= 0 ? 1.0 : n.kcal;
    final lower = f.name.toLowerCase();

    if (preferences.macroMode == 'low_carb_high_protein') {
      bonus += (n.proteinG / kcal * 100) * 1.5 - (n.carbsG / kcal * 100) * 0.6;
    } else if (preferences.macroMode == 'keto') {
      bonus += (n.fatG / kcal * 100) * 1.5 - (n.carbsG / kcal * 100) * 1.8;
    }
    if (preferences.eatingStyle == 'traditional' && lower.contains('cơm')) {
      bonus += 8.0;
    }
    for (final p in preferences.preferredProteins) {
      final keyword = switch (p) {
        'Thịt bò' => 'bò',
        'Thịt heo' => 'heo',
        'Thịt gà' => 'gà',
        'Hải sản' => 'tôm',
        'Cá' => 'cá',
        'Trứng' => 'trứng',
        'Sữa' => 'sữa',
        'Đậu và hạt' => 'đậu',
        'Thịt dê và cừu' => 'dê',
        _ => p.toLowerCase(),
      };
      if (lower.contains(keyword)) bonus += 10.0;
    }
    return bonus;
  }

  for (var day = 0; day < daysCount; day++) {
    final date = DateTime(start.year, start.month, start.day + day);
    final key = localDateKey(date);
    final fixed = existing.where((p) => localDateKey(p.date) == key).toList();
    final fixedKcal = fixed.fold(0.0, (sum, p) => sum + p.totals.kcal);
    final target = targetForDate(targets, key)?.kcalTarget;
    if (target != null && (!target.isFinite || target <= 0)) {
      throw const FormatException(
        'Mục tiêu kcal chưa hợp lệ. Hãy kiểm tra lại mục tiêu.',
      );
    }
    final missing = shares.keys
        .where((type) => activeMeals.contains(type))
        .where((type) => !fixed.any((p) => p.type == type))
        .toList();
    final shareTotal = missing.fold(0.0, (sum, t) => sum + shares[t]!);
    final dayDrafts = <MealDraft>[];
    String? dayBatchMainId;
    for (final type in missing) {
      if (target != null && fixedKcal >= target) continue;
      final preferred = mains
          .where(
            (f) => type == MealType.breakfast
                ? RegExp('^(phở|bún|cháo|bánh mì|xôi|hủ tiếu|bánh cuốn|mì)')
                    .hasMatch(f.name.toLowerCase())
                : preferences?.eatingStyle == 'traditional'
                ? RegExp('^cơm|thịt|cá|gà|đậu').hasMatch(f.name.toLowerCase())
                : RegExp('^cơm|^bún|^phở|^mì|gà|cá|thịt|đậu')
                    .hasMatch(f.name.toLowerCase()),
          )
          .toList();
      final basePool = type == MealType.snack && sides.isNotEmpty
          ? sides
          : (preferred.isEmpty ? mains : preferred);
      if (preferences != null) {
        basePool.sort(
          (a, b) => preferenceScore(b).compareTo(preferenceScore(a)),
        );
      }
      // If "Nấu một lần, dùng cả ngày", reuse lunch dish for dinner on the same day.
      List<FoodCatalogItem> pool;
      if (preferences?.cookingMode == 'cook_once' &&
          dayBatchMainId != null &&
          (type == MealType.lunch || type == MealType.dinner)) {
        final batch = basePool.where((f) => f.id == dayBatchMainId).toList();
        pool = batch.isNotEmpty ? batch : basePool;
      } else {
        final freshPool = basePool
            .where((f) => !usedMainIds.contains(f.id))
            .toList();
        pool = freshPool.isNotEmpty ? freshPool : basePool;
      }
      final offset = preferences != null
          ? 0
          : (goal == null ? day % pool.length : (day * 2) % pool.length);
      final ordered = [
        ...pool.skip(offset),
        ...pool.take(offset),
      ];
      final desired = target == null
          ? null
          : (target - fixedKcal) * shares[type]! / shareTotal;
      final items = desired == null
          ? [
              MealItemSnapshot.fromCatalog(
                ordered.first,
                ordered.first.servingGrams!,
              ),
            ]
          : _fitMeal(ordered, sides, desired);
      if (items.isNotEmpty) {
        usedMainIds.add(items.first.foodId);
        if (type == MealType.lunch || type == MealType.breakfast) {
          dayBatchMainId ??= items.first.foodId;
        }
      }
      dayDrafts.add(
        MealDraft(
          type: type,
          consumedAt: DateTime(date.year, date.month, date.day, switch (type) {
            MealType.breakfast => 7,
            MealType.lunch => 12,
            MealType.dinner => 18,
            MealType.snack => 15,
          }),
          items: items,
          source: MealSource.manual,
        ),
      );
    }
    drafts.addAll(dayDrafts);
    summaries.add(
      MealPlanDaySummary(
        date,
        target,
        fixedKcal + dayDrafts.fold(0.0, (sum, d) => sum + d.totals.kcal),
      ),
    );
  }
  return MealPlanSuggestion(drafts, summaries);
}

/// Returns up to [limit] goal-matched alternative dishes fitted to [desiredKcal]
/// so users can swap a meal in one tap.
List<List<MealItemSnapshot>> suggestMealSwapOptions({
  required MealType type,
  required List<FoodCatalogItem> catalog,
  double? desiredKcal,
  Set<String> excludeFoodIds = const {},
  FoodDietPreference diet = FoodDietPreference.general,
  FoodAvoidance avoidance = const FoodAvoidance.none(),
  HealthGoal? goal,
  int limit = 6,
}) {
  final mains = _eligibleMains(catalog, diet, avoidance, goal);
  final sides = _eligibleSides(catalog, diet, avoidance, goal);
  final pool = type == MealType.snack && sides.isNotEmpty
      ? sides
      : mains;
  final candidates = pool
      .where((f) => !excludeFoodIds.contains(f.id))
      .take(limit * 3)
      .toList();
  final options = <List<MealItemSnapshot>>[];
  for (final food in candidates) {
    if (options.length >= limit) break;
    if (desiredKcal == null || desiredKcal <= 0) {
      options.add([MealItemSnapshot.fromCatalog(food, food.servingGrams!)]);
    } else {
      final grams = (desiredKcal / food.nutritionPer100g.kcal * 100)
          .clamp(
            food.servingGrams! * .5,
            (food.servingGrams! * 2).clamp(1, 1000),
          )
          .toDouble();
      options.add([
        MealItemSnapshot.fromCatalog(
          food,
          double.parse(grams.toStringAsFixed(1)),
        ),
      ]);
    }
  }
  return options;
}

List<MealItemSnapshot> _fitMeal(
  List<FoodCatalogItem> mains,
  List<FoodCatalogItem> sides,
  double desired,
) {
  List<MealItemSnapshot>? best;
  var bestScore = double.infinity;
  double gramsFor(FoodCatalogItem food, double kcal) =>
      (kcal / food.nutritionPer100g.kcal * 100)
          .clamp(
            food.servingGrams! * .5,
            (food.servingGrams! * 2).clamp(1, 1000),
          )
          .toDouble();
  for (final food in mains) {
    final main = MealItemSnapshot.fromCatalog(
      food,
      double.parse(gramsFor(food, desired).toStringAsFixed(1)),
    );
    final alternatives = <List<MealItemSnapshot>>[
      [main],
    ];
    for (final side in sides) {
      if (side.id == food.id || desired - main.nutrition.kcal < 30) continue;
      alternatives.add([
        main,
        MealItemSnapshot.fromCatalog(
          side,
          double.parse(
            gramsFor(side, desired - main.nutrition.kcal).toStringAsFixed(1),
          ),
        ),
      ]);
    }
    for (final items in alternatives) {
      final kcal = items.fold(0.0, (sum, i) => sum + i.nutrition.kcal);
      final score = (kcal - desired).abs() + items.length * .05;
      // Keep the rotated choice when fits differ by less than 0.5% (at least
      // 1 kcal), rather than repeating one dish for a rounding difference.
      if (best == null || score < bestScore - (desired * .005).clamp(1, 10)) {
        bestScore = score;
        best = items;
      }
    }
  }
  return best!;
}
