import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate/features/activity/models/goal_workout_plan.dart';
import 'package:healthmate/features/activity/models/guided_workout.dart';
import 'package:healthmate/features/nutrition/data/bundled_vietnamese_foods.dart';
import 'package:healthmate/features/nutrition/models/nutrition_models.dart';
import 'package:healthmate/features/nutrition_targets/models/nutrition_target.dart';
import 'package:healthmate/features/profile/models/health_goal.dart';
import 'package:healthmate/features/wellness/models/meal_plan_suggestion.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('GoalMealStrategy and suggestMealPlan adapt across all 5 goals', () async {
    final catalog = await loadBundledVietnameseFoods();
    final start = DateTime(2026, 11, 23);
    final targets = [
      const NutritionTarget(
        effectiveFromDateKey: '2026-11-01',
        kcalTarget: 2100,
        proteinGTarget: 130,
        carbsGTarget: 240,
        fatGTarget: 65,
      ),
    ];

    for (final goal in HealthGoal.values) {
      final strategy = GoalMealStrategy.forGoal(goal);
      expect(strategy.title, isNotEmpty);
      expect(strategy.badge, isNotEmpty);
      final shareSum = strategy.shares.values.fold(0.0, (a, b) => a + b);
      expect(shareSum, closeTo(1.0, 1e-6));

      final plan = suggestMealPlan(
        start: start,
        catalog: catalog,
        existing: const [],
        targets: targets,
        goal: goal,
      );
      expect(plan.summaries, hasLength(7));
      expect(plan.drafts, isNotEmpty);

      final firstLunch = plan.drafts.firstWhere((d) => d.type == MealType.lunch);
      final swaps = suggestMealSwapOptions(
        type: MealType.lunch,
        catalog: catalog,
        desiredKcal: firstLunch.totals.kcal,
        excludeFoodIds: {firstLunch.items.first.foodId},
        goal: goal,
      );
      expect(swaps, isNotEmpty);
      expect(
        swaps.every((s) => s.first.foodId != firstLunch.items.first.foodId),
        isTrue,
      );
    }
  });

  test('buildGoalWorkoutRoadmap covers all 5 goals with 7-day schedules', () {
    for (final goal in HealthGoal.values) {
      final roadmap = buildGoalWorkoutRoadmap(
        goal: goal,
        workouts: GuidedWorkouts.all,
      );
      expect(roadmap.days, hasLength(7));
      expect(roadmap.days.map((d) => d.weekday).toList(), [1, 2, 3, 4, 5, 6, 7]);
      final activeCount = roadmap.days.where((d) => !d.isRestDay).length;
      expect(activeCount, roadmap.sessionsPerWeek);
      expect(roadmap.recommendedWorkoutIds, isNotEmpty);
    }
  });
}
