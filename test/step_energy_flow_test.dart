import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate/app.dart';
import 'package:healthmate/features/activity/models/activity_log.dart';
import 'package:healthmate/features/nutrition/models/nutrition_models.dart';
import 'package:healthmate/features/nutrition_targets/models/nutrition_target.dart';
import 'package:healthmate/features/profile/models/body_metric.dart';
import 'package:healthmate/features/wellness/models/energy_budget.dart';
import 'package:healthmate/features/wellness/presentation/energy_panel.dart';
import 'package:healthmate/features/wellness/providers/energy_providers.dart';
import 'support/fake_activity_repository.dart';
import 'support/fake_energy_repository.dart';
import 'support/fake_health_profile_repository.dart';
import 'support/fake_nutrition_repository.dart';
import 'support/fake_nutrition_target_repository.dart';
import 'support/load_icon_font.dart';
import 'support/test_app.dart';

final _now = DateTime(2026, 11, 28, 12);
const _day = '2026-11-28', _uid = 'test-uid';

FakeNutritionTargetRepository _targets() =>
    FakeNutritionTargetRepository()
      ..byUid[_uid] = {
        '2026-01-01': const NutritionTarget(
          effectiveFromDateKey: '2026-01-01',
          kcalTarget: 1800,
        ),
      };

FakeHealthProfileRepository _profile({bool hasWeight = true}) =>
    FakeHealthProfileRepository(
      profile: FakeHealthProfileRepository.testProfile,
      metrics: [
        if (hasWeight)
          BodyMetric(
            id: 'weight',
            weightKg: 80,
            measuredAt: _now.subtract(const Duration(days: 1)),
            note: '',
            createdAt: null,
            updatedAt: null,
          ),
      ],
    );

Future<void> _showSteps(
  WidgetTester tester,
  ProviderContainer container, {
  int steps = 10000,
}) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: StepEnergyCard(steps: steps)),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final button = find.byKey(ValueKey(key));
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadIconFont);

  testWidgets(
    'step credit requires confirmation, stays fixed as steps grow, replaces on update and can be undone',
    (tester) async {
      final energy = FakeEnergyRepository()
        ..preferences[_uid] = const WellnessPreferences(
          stepLengthCm: 100,
          baselineSteps: 5000,
        );
      final nutrition = FakeNutritionRepository(
        meals: [
          MealLog(
            id: 'meal',
            type: MealType.breakfast,
            consumedAt: _now,
            dateKey: _day,
            items: const [],
            totals: const NutritionTotals(kcal: 1200),
            source: MealSource.manual,
          ),
        ],
      );
      final c = await pumpApp(
        tester,
        dashboardNow: _now,
        energyRepository: energy,
        profileRepository: _profile(),
        targetRepository: _targets(),
        nutritionRepository: nutrition,
      );
      await _showSteps(tester, c);
      expect(find.textContaining('khoảng 200 kcal'), findsOneWidget);
      expect(energy.adjustments, isEmpty);
      expect(c.read(dailyEnergyBudgetProvider(_day)).value!.adjustmentKcal, 0);

      await _tap(tester, 'confirm-step-budget');
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('save-step-budget')),
            )
            .onPressed,
        isNull,
      );
      expect(energy.adjustments, isEmpty);
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(energy.adjustments, isEmpty);

      await _tap(tester, 'confirm-step-budget');
      await _tap(tester, 'ack-step-budget');
      await _tap(tester, 'save-step-budget');
      expect(energy.adjustments['$_uid/$_day']!.kcal, 200);
      expect(find.text('Bước chân đã trừ hôm nay: 200 kcal'), findsOneWidget);
      expect(find.text('Nạp ròng: 1200 − 200 = 1000 kcal'), findsOneWidget);
      expect(find.text('Còn theo nhật ký: 800 kcal'), findsOneWidget);

      await _showSteps(tester, c, steps: 12500);
      expect(find.textContaining('khoảng 300 kcal'), findsOneWidget);
      expect(
        c.read(dailyEnergyBudgetProvider(_day)).value!.adjustmentKcal,
        200,
      );
      await _tap(tester, 'confirm-step-budget');
      await _tap(tester, 'ack-step-budget');
      await tester.enterText(
        find.byKey(const ValueKey('step-adjustment-kcal')),
        '301',
      );
      await _tap(tester, 'save-step-budget');
      expect(find.byType(StepAdjustmentDialog), findsOneWidget);
      expect(energy.adjustments['$_uid/$_day']!.kcal, 200);
      await tester.enterText(
        find.byKey(const ValueKey('step-adjustment-kcal')),
        '250',
      );
      await _tap(tester, 'save-step-budget');
      expect(energy.adjustments.length, 1);
      expect(
        c.read(dailyEnergyBudgetProvider(_day)).value!.adjustmentKcal,
        250,
      );
      expect(nutrition.meals.single.totals.kcal, 1200);

      await tester.pumpWidget(
        UncontrolledProviderScope(container: c, child: const HealthMateApp()),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('1.200 − 250 = 950 kcal'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('today-remaining-energy')))
            .data,
        '850',
      );

      await _showSteps(tester, c, steps: 12500);
      await _tap(tester, 'clear-step-budget');
      expect(energy.adjustments, isEmpty);
      expect(c.read(dailyEnergyBudgetProvider(_day)).value!.adjustmentKcal, 0);
      expect(find.byKey(const ValueKey('steps-applied-kcal')), findsNothing);
      expect(find.text('Còn theo nhật ký: 600 kcal'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final reason in ['baseline', 'weight', 'activity']) {
    testWidgets('step credit stays unavailable without $reason eligibility', (
      tester,
    ) async {
      final energy = FakeEnergyRepository()
        ..preferences[_uid] = WellnessPreferences(
          stepLengthCm: 100,
          baselineSteps: reason == 'baseline' ? null : 5000,
        );
      final activities = FakeActivityRepository();
      if (reason == 'activity') {
        await activities.add(
          uid: _uid,
          draft: ActivityLogDraft(
            type: ActivityType.walking,
            durationMinutes: 20,
            performedAt: _now,
          ),
        );
      }
      final c = await pumpApp(
        tester,
        dashboardNow: _now,
        energyRepository: energy,
        profileRepository: _profile(hasWeight: reason != 'weight'),
        targetRepository: _targets(),
        activityRepository: activities,
      );
      await _showSteps(tester, c);
      expect(find.byKey(const ValueKey('confirm-step-budget')), findsNothing);
      expect(energy.adjustments, isEmpty);
      expect(c.read(dailyEnergyBudgetProvider(_day)).value!.adjustmentKcal, 0);
      expect(tester.takeException(), isNull);
    });
  }
}
