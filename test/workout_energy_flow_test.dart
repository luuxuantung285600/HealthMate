import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate/core/router/app_router.dart';
import 'package:healthmate/core/router/app_routes.dart';
import 'package:healthmate/core/utils/local_date_key.dart';
import 'package:healthmate/features/activity/models/activity_log.dart';
import 'package:healthmate/features/dashboard/presentation/widgets/mfp_calories_card.dart';
import 'package:healthmate/features/nutrition_targets/models/nutrition_target.dart';
import 'package:healthmate/features/profile/models/body_metric.dart';
import 'package:healthmate/features/wellness/providers/energy_providers.dart';
import 'support/fake_activity_repository.dart';
import 'support/fake_auth_repository.dart';
import 'support/fake_health_profile_repository.dart';
import 'support/fake_nutrition_target_repository.dart';
import 'support/load_icon_font.dart';
import 'support/test_app.dart';

void main() {
  setUpAll(loadIconFont);
  testWidgets(
    'live workout estimate survives finish and credits the selected day only after saving',
    (tester) async {
      final now = DateTime.now(), uid = FakeAuthRepository.testUser.uid;
      final activities = FakeActivityRepository();
      final targets = FakeNutritionTargetRepository()
        ..byUid[uid] = {
          '2026-01-01': const NutritionTarget(
            effectiveFromDateKey: '2026-01-01',
            kcalTarget: 1800,
          ),
        };
      final profile = FakeHealthProfileRepository(
        profile: FakeHealthProfileRepository.testProfile,
        metrics: [
          BodyMetric(
            id: 'before',
            weightKg: 60,
            measuredAt: now.subtract(const Duration(days: 1)),
            note: '',
            createdAt: now,
            updatedAt: now,
          ),
        ],
      );
      final c = await pumpApp(
        tester,
        activityRepository: activities,
        profileRepository: profile,
        targetRepository: targets,
      );
      c
          .read(appRouterProvider)
          .go('${AppRoutes.workouts}/full_body/session?pace=standard');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('pause-workout')));
      await tester.pumpAndSettle();
      final met = find.byKey(const ValueKey('activity-met-strength'));
      await tester.ensureVisible(met);
      await tester.tap(met);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Thể dục vừa').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('đủ 1 phút vận động'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('activity-include-budget')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('pause-workout')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 89));
      await tester.tap(find.byKey(const ValueKey('pause-workout')));
      await tester.pumpAndSettle();
      expect(find.textContaining('≈ 3 kcal vận động thêm'), findsOneWidget);
      expect(activities.addCalls, 0);
      await tester.tap(find.byKey(const ValueKey('finish-workout')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-end-workout')));
      await tester.pumpAndSettle();
      expect(find.textContaining('≈ 3 kcal vận động thêm'), findsOneWidget);
      final include = find.byKey(const ValueKey('activity-include-budget'));
      await tester.ensureVisible(include);
      await tester.tap(include);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-workout')));
      await tester.pumpAndSettle();
      final day = localDateKey(now);
      c.read(appRouterProvider).go(AppRoutes.dashboard);
      await tester.pumpAndSettle();
      expect(
        c.read(dailyEnergyBudgetProvider(day)).value!.adjustmentKcal,
        closeTo(2.8 * 60 * 64 / 3600, 1e-8),
      );
      expect(activities.addCalls, 1);
      await activities.add(
        uid: uid,
        draft: ActivityLogDraft(
          type: ActivityType.walking,
          durationMinutes: 10,
          performedAt: now,
          note: 'Chưa có ước tính',
        ),
      );
      c.read(appRouterProvider).go(AppRoutes.dashboard);
      await tester.pumpAndSettle();
      expect(find.textContaining('≥ 3'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-net-energy')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'net intake explains 1200 minus 200 with 800 remaining and leaves food intake intact',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MfpCaloriesCard(
                consumed: 1200,
                target: 2000,
                exerciseCalories: 200,
                budgetAdjustmentKcal: 200,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('1.200 − 200 = 1.000 kcal'), findsOneWidget);
      expect(find.textContaining('Mục tiêu gốc: 1.800 kcal'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('today-recorded-energy')))
            .data,
        '1.200',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('today-remaining-energy')))
            .data,
        '800',
      );
    },
  );
}
