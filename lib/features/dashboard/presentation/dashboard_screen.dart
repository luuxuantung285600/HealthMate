import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/profile_avatar.dart';
import '../../../core/theme/home_palette.dart';
import '../../../core/config/app_feature_flags.dart';
import '../../journal/providers/journal_quick_action_provider.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_meal_visuals.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/local_date_key.dart';
import '../../../core/widgets/app_card.dart';
import '../../../shared/providers/local_clock_provider.dart';
import '../../auth/providers/auth_providers.dart';
import '../../activity/models/activity_log.dart';
import '../../activity/providers/activity_providers.dart';
import '../../journal/providers/journal_date_provider.dart';
import '../../journal/presentation/journal_meal_entry.dart';
import '../../nutrition/models/nutrition_models.dart';
import '../../nutrition/providers/nutrition_providers.dart';
import '../../nutrition_targets/providers/nutrition_target_providers.dart';
import '../../wellness/providers/energy_providers.dart';
import '../../wellness/providers/wellness_providers.dart';
import '../../wellness/models/wellness_models.dart';
import '../../nutrition_targets/presentation/nutrition_target_form.dart';
import '../../nutrition_targets/presentation/personal_nutrition_planner.dart';
import '../../premium/providers/play_billing_providers.dart';
import '../../premium/providers/premium_providers.dart';
import '../../water/models/water_log.dart';
import '../../water/providers/water_providers.dart';
import '../../water/presentation/quick_water_entry.dart';
import '../providers/dashboard_providers.dart';
import 'widgets/mfp_calories_card.dart';
import 'widgets/home_dashboard_page.dart';
import 'widgets/home_day_selector.dart';
import 'widgets/home_wellness_cards.dart';
import 'widgets/mfp_meal_card.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});
  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  DateTime? _selected;
  bool _opening = false;
  bool _sleepBusy = false;
  void _selectDay(DateTime date) {
    final day = localDateOnly(date);
    setState(() => _selected = day);
    ref.read(journalDateProvider.notifier).select(day);
  }

  Future<void> _chooseDay(DateTime day, DateTime today) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(2020),
      lastDate: today,
      helpText: 'Chọn ngày theo dõi',
      builder: (context, child) =>
          Theme(data: HomePalette.of(this.context), child: child!),
    );
    if (selected != null && mounted) _selectDay(selected);
  }

  void _viewJournal(DateTime day) {
    ref.read(journalDateProvider.notifier).select(day);
    context.go(AppRoutes.journal);
  }

  void _quickEntry(DateTime day, JournalQuickAction action) {
    _viewJournal(day);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(journalQuickActionProvider.notifier).request(action);
      }
    });
  }

  Future<void> _enterMeal(DateTime day, MealType type, {MealLog? copy}) async {
    if (_opening) return;
    final uid = ref.read(authSessionProvider).value?.uid;
    if (uid == null) return;
    // Keep the auto-disposed catalog alive for this one entry flow only.
    final catalogSubscription = ref.listenManual(
      foodCatalogProvider,
      (_, _) {},
    );
    setState(() => _opening = true);
    try {
      final catalog = await ref
          .read(foodCatalogProvider.future)
          .timeout(const Duration(seconds: 15));
      if (!mounted || ref.read(authSessionProvider).value?.uid != uid) return;
      final now = ref.read(currentLocalTimeProvider)();
      await openJournalMealForm(
        context,
        ref,
        catalog,
        initialConsumedAt: DateTime(
          day.year,
          day.month,
          day.day,
          now.hour,
          now.minute,
        ),
        initialType: type,
        duplicateFrom: copy,
      );
    } catch (error, stack) {
      assert(() {
        debugPrint('Meal entry error: ${error.runtimeType}');
        debugPrintStack(stackTrace: stack);
        return true;
      }());
      if (mounted && ref.read(authSessionProvider).value?.uid == uid) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Chưa mở được form bữa ăn. Hãy thử lại.'),
          ),
        );
      }
    } finally {
      catalogSubscription.close();
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _quickAddWater(DateTime day) async {
    final now = ref.read(currentLocalTimeProvider)();
    await addQuickWater(
      context,
      ref,
      WaterLogDraft(
        amountMl: 250,
        consumedAt: DateTime(
          day.year,
          day.month,
          day.day,
          now.hour,
          now.minute,
        ),
      ),
    );
  }

  Future<void> _toggleSleepTimer(DateTime? activeStart) async {
    if (_sleepBusy) return;
    final uid = ref.read(authSessionProvider).value?.uid;
    if (uid == null) return;
    setState(() => _sleepBusy = true);
    try {
      final repo = ref.read(wellnessRepositoryProvider);
      if (activeStart == null) {
        await repo.startSleep(uid);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã bắt đầu đếm giờ ngủ.')),
        );
      } else {
        final now = DateTime.now();
        final end = now.isAfter(activeStart)
            ? now
            : activeStart.add(const Duration(seconds: 1));
        await repo.saveSleep(
          uid,
          activeStart,
          end,
          finishTimer: true,
          expectedTimerStart: activeStart,
        );
        if (!mounted) return;
        final d = end.difference(activeStart);
        final h = d.inHours;
        final m = d.inMinutes.remainder(60);
        final durLabel = h > 0
            ? (m == 0 ? '${h}g' : '${h}g ${m}p')
            : (m > 0 ? '${m}p' : '${d.inSeconds} giây');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã lưu giấc ngủ ($durLabel) vào Thói quen của bạn.',
            ),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      final message = error is FormatException
          ? error.message
          : 'Chưa cập nhật được giấc ngủ. Hãy thử lại.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _sleepBusy = false);
    }
  }

  void _retry(DateTime day) {
    ref.invalidate(mealLogsProvider(day));
    ref.invalidate(waterLogsProvider(localDateKey(day)));
    ref.invalidate(activityLogsProvider(localDateKey(day)));
  }

  @override
  Widget build(BuildContext context) {
    if (!TickerMode.valuesOf(context).enabled) return const SizedBox.shrink();
    final today = ref.watch(dashboardTodayProvider);
    final day = _selected ?? today;
    final previous = DateTime(day.year, day.month, day.day - 1);
    final key = localDateKey(day);
    if (localDateKey(ref.read(journalDateProvider)) != key) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && TickerMode.valuesOf(context).enabled) {
          ref.read(journalDateProvider.notifier).select(day);
        }
      });
    }
    final previousMeals = ref.watch(mealLogsProvider(previous));
    final mealsState = ref.watch(mealLogsProvider(day));
    final waterState = ref.watch(waterLogsProvider(key));
    final activityState = ref.watch(activityLogsProvider(key));
    final targetState = ref.watch(nutritionTargetProvider(key));
    final budgetState = ref.watch(dailyEnergyBudgetProvider(key));
    final stepState = ref.watch(stepHistoryProvider);
    final sleepState = ref.watch(sleepHistoryProvider);
    final sleepStartState = ref.watch(sleepStartProvider);
    final activeSleepStart = sleepStartState.value;
    final daySteps = stepState.value
        ?.where((s) => s.day == key)
        .firstOrNull
        ?.steps;
    final daySleep = _sleepForDay(sleepState.value ?? const <SleepLog>[], day);
    final budget = !budgetState.isLoading && !budgetState.hasError
        ? budgetState.value
        : null;
    final action = ref.watch(waterControllerProvider);
    final meals = mealsState.value ?? const <MealLog>[];
    final mealReady = !mealsState.isLoading && !mealsState.hasError;
    final totals = mealReady ? totalMealNutrition(meals) : null;
    final water = waterState.value ?? const <WaterLog>[];
    final activities = activityState.value ?? const <ActivityLog>[];
    final activityReady = !activityState.isLoading && !activityState.hasError;
    // Missing activity calories are not evidence of a zero burn. Keep minutes
    // visible when any log has no estimate; never credit these into the budget.
    final completeActivityCalories =
        activityReady && activities.every((a) => a.caloriesBurned != null);
    final states = [mealsState, waterState, activityState];
    final hasError = states.any((s) => s.hasError);
    final theme = Theme.of(context);
    final targetReady = !targetState.isLoading && !targetState.hasError;
    final oldMeals = !previousMeals.isLoading && !previousMeals.hasError
        ? previousMeals.value ?? const <MealLog>[]
        : const <MealLog>[];
    final weekTotals = <String, NutritionTotals>{
      if (totals != null && totals.kcal > 0) key: totals,
      if (oldMeals.isNotEmpty)
        localDateKey(previous): totalMealNutrition(oldMeals),
    };
    final clockNow = ref.watch(localClockProvider);
    final isPremium =
        (ref.watch(verifiedMembershipProvider).value?.activeAt(clockNow) ??
            false) ||
        (ref.watch(premiumMembershipProvider).value?.activeAt(clockNow) ??
            false);
    final isDark = theme.brightness == Brightness.dark;
    return HomeDashboardPage(
      key: const ValueKey('dashboard-screen'),
      header: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Tooltip(
            message: isPremium ? 'HealthMate Premium' : 'Nâng cấp Premium',
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: Ink(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: isPremium
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFFFFDF6B),
                            Color(0xFFF59E0B),
                            Color(0xFFD97706),
                          ],
                        )
                      : LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? const [
                                  Color(0xFF8B97A8),
                                  Color(0xFF5D6878),
                                  Color(0xFF424B59),
                                ]
                              : const [
                                  Color(0xFFF1F5F9),
                                  Color(0xFFCBD5E1),
                                  Color(0xFF94A3B8),
                                ],
                        ),
                  border: Border.all(
                    color: isPremium
                        ? const Color(0xFFFFF3B0).withValues(alpha: 0.75)
                        : (isDark
                              ? const Color(0xFFCBD5E1).withValues(alpha: 0.35)
                              : Colors.white.withValues(alpha: 0.85)),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isPremium
                          ? const Color(0xFFF59E0B).withValues(alpha: 0.36)
                          : const Color(0xFF64748B).withValues(alpha: 0.22),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: InkWell(
                  key: const ValueKey('home-premium'),
                  onTap: () => context.push(AppRoutes.premium),
                  customBorder: const CircleBorder(),
                  child: Center(
                    child: Icon(
                      AppIcons.crown,
                      size: 20,
                      color: isPremium
                          ? Colors.white
                          : (isDark
                                ? const Color(0xFFF8FAFC)
                                : const Color(0xFF475569)),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ProfileAvatar(size: 40),
              const SizedBox(width: 10),
              _TodayCalendarButton(
                key: const ValueKey('today-date-picker'),
                dayNumber: today.day,
                onTap: () => _chooseDay(day, today),
              ),
            ],
          ),
        ],
      ),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeDaySelector(
            day: day,
            today: today,
            dayTotals: weekTotals,
            onSelected: _selectDay,
          ),
          const SizedBox(height: 12),
          if (hasError) ...[
            _LoadErrorCard(onRetry: () => _retry(day)),
            const SizedBox(height: 12),
          ],
          MfpCaloriesCard(
            key: const ValueKey('dashboard-today-card'),
            editKey: const ValueKey('today-target-edit'),
            dayBadgeLabel: day == today
                ? 'Hôm nay'
                : '${day.day}/${day.month}',
            nutritionTarget: targetReady ? targetState.value : null,
            onViewReport: () => context.go(AppRoutes.progress),
            onViewMeals: () => _viewJournal(day),
            onViewActivity: () => _viewJournal(day),
            exerciseCalories:
                activityReady &&
                    (activities.isEmpty ||
                        activities.any((a) => a.caloriesBurned != null))
                ? totalCaloriesBurned(
                    activities.where((a) => a.caloriesBurned != null),
                  )
                : null,
            exerciseCaloriesPartial:
                activityReady &&
                !completeActivityCalories &&
                activities.any((a) => a.caloriesBurned != null),
            budgetAdjustmentKcal: budget?.adjustmentKcal ?? 0,
            exerciseMinutes: activityReady
                ? totalActivityMinutes(activities)
                : null,
            onPersonalize:
                targetReady && targetState.value == null && day == today
                ? () => openPersonalNutritionPlanner(context)
                : null,
            targetStatus: targetState.isLoading || budgetState.isLoading
                ? 'Đang tải mục tiêu dinh dưỡng…'
                : targetState.hasError || budgetState.hasError
                ? 'Chưa tải được mục tiêu.'
                : null,
            consumed: totals?.kcal,
            nutritionTotals: totals,
            target: budget?.kcalTarget,
            budgetNote: budget != null && budget.adjustmentKcal > 0
                ? 'Gốc ${budget.baseTarget.kcalTarget.round()} + vận động đã xác nhận ${budget.adjustmentKcal.round()} kcal (ước tính)'
                : budget?.hasUnappliedAdjustment == true
                ? budget!.explanation
                : null,
            onEditTarget: targetReady
                ? () => openNutritionTargetForm(
                    context,
                    ref,
                    key == localDateKey(today) ? targetState.value : null,
                  )
                : null,
          ),
        ],
      ),
      children: [
        if (day != today)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Ghi cho ngày ${DateFormat('dd/MM/yyyy').format(day)}',
              key: const ValueKey('today-entry-date'),
              style: theme.textTheme.bodySmall,
            ),
          ),
        if (targetState.hasError)
          TextButton(
            onPressed: () => ref.invalidate(nutritionTargetProvider(key)),
            child: const Text('Chưa tải được mục tiêu · Thử lại'),
          ),
        if (budgetState.hasError && !targetState.hasError)
          TextButton(
            onPressed: () => retryEnergyBudget(ref, key),
            child: const Text('Chưa tải đủ ngân sách · Thử lại'),
          ),
        const _HomeSectionDivider(),
        const SizedBox(height: 18),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                'Bữa ăn hôm nay',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (ref.watch(appFeatureFlagsProvider).foodScannerEnabled) ...[
              IconButton(
                key: const ValueKey('today-shortcut-scan'),
                tooltip: 'Chụp món ăn',
                onPressed: () => _quickEntry(day, JournalQuickAction.scanFood),
                style: IconButton.styleFrom(
                  backgroundColor: theme.brightness == Brightness.dark
                      ? const Color(0xFF222430)
                      : const Color(0xFFF3F4F8),
                  foregroundColor: theme.colorScheme.onSurface,
                  minimumSize: const Size(48, 48),
                  fixedSize: const Size(48, 48),
                  shape: const CircleBorder(),
                ),
                icon: const Icon(AppIcons.camera, size: 21),
              ),
              const SizedBox(width: 8),
            ],
            IconButton(
              key: const ValueKey('today-add-meal'),
              tooltip: 'Thêm bữa ăn',
              onPressed: _opening
                  ? null
                  : () => _quickEntry(day, JournalQuickAction.addMeal),
              style: IconButton.styleFrom(
                backgroundColor: theme.brightness == Brightness.dark
                    ? const Color(0xFF222430)
                    : const Color(0xFFF3F4F8),
                foregroundColor: theme.colorScheme.onSurface,
                minimumSize: const Size(48, 48),
                fixedSize: const Size(48, 48),
                shape: const CircleBorder(),
              ),
              icon: const Icon(AppIcons.plusBold, size: 22),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final type in MealType.values) ...[
          Builder(
            builder: (context) {
              final entries = meals.where((m) => m.type == type).toList();
              final mealItems = entries.expand((m) => m.items).toList();
              final last = oldMeals.where((m) => m.type == type).firstOrNull;
              final mealTotals = entries.isEmpty
                  ? null
                  : totalMealNutrition(entries);
              return MfpMealCard(
                key: ValueKey('today-meal-${type.name}'),
                icon: AppMealVisuals.icon(type),
                accent: AppMealVisuals.color(context, type),
                mealName: type.label,
                items: mealItems,
                totals: mealTotals,
                onLogTap: _opening ? null : () => _enterMeal(day, type),
                summary: !mealReady
                    ? (mealsState.hasError
                          ? 'Chưa tải được bữa ăn'
                          : 'Đang tải…')
                    : entries.isEmpty
                    ? null
                    : mealItems.map((item) => item.name).take(3).join(', '),
                onView: entries.isEmpty ? null : () => _viewJournal(day),
                recentMealHint: last?.items.map((item) => item.name).join(', '),
                onQuickAddTap: last == null || _opening
                    ? null
                    : () => _enterMeal(day, type, copy: last),
              );
            },
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 12),
        const _HomeSectionDivider(),
        const SizedBox(height: 20),
        Text(
          'Hoạt động & sức khỏe',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        HomeWellnessCards(
          steps: daySteps,
          stepsLoading: stepState.isLoading,
          waterMl: totalWaterMl(water),
          waterLoading: waterState.isLoading || waterState.hasError,
          waterActionLoading: action.isLoading,
          onQuickAddWater: () => _quickAddWater(day),
          sleepLog: daySleep,
          sleepLoading: sleepState.isLoading,
          sleepActiveStart: activeSleepStart,
          sleepActionLoading: _sleepBusy,
          onToggleSleepTimer: () => _toggleSleepTimer(activeSleepStart),
        ),
        const SizedBox(height: 24),
        const _HomeSectionDivider(),
        const SizedBox(height: 20),
        Text(
          'Lối sống & kế hoạch',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        _HomeHabitsBar(
          key: const ValueKey('home-habits-bar'),
          onTap: () => context.push(AppRoutes.wellness),
        ),
      ],
    );
  }
}

SleepLog? _sleepForDay(List<SleepLog> logs, DateTime day) {
  final targetKey = localDateKey(day);
  final matches = logs.where((s) => localDateKey(s.end.toLocal()) == targetKey);
  if (matches.isEmpty) return null;
  return matches.reduce((a, b) => b.end.isAfter(a.end) ? b : a);
}

class _HomeSectionDivider extends StatelessWidget {
  const _HomeSectionDivider();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Divider(
      height: 1,
      thickness: 1,
      color: isDark
          ? Colors.white.withValues(alpha: 0.08)
          : const Color(0xFFE4E7F0),
    );
  }
}

class _HomeHabitsBar extends StatelessWidget {
  const _HomeHabitsBar({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF151824) : Colors.white;
    final borderCol = isDark
        ? const Color(0xFF2D3348)
        : const Color(0xFFE2E6F2);
    final accent = isDark ? const Color(0xFFA78BFA) : const Color(0xFF6D28D9);
    final chipBg = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : const Color(0xFFF3F4F9);
    final chipText = isDark
        ? const Color(0xFFD1D5E5)
        : const Color(0xFF475569);

    const tags = ['Bước chân', 'Giấc ngủ', 'Nhắc bữa', 'Thực đơn'];

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderCol),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.045),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 14, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? const [Color(0xFF3B2878), Color(0xFF241B4D)]
                              : const [Color(0xFFEDE9FE), Color(0xFFDDD6FE)],
                        ),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(AppIcons.sparkles, color: accent, size: 21),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Thói quen của bạn',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Quản lý lịch sinh hoạt hằng ngày',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDark ? 0.2 : 0.1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Mở',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(AppIcons.chevronRight, size: 14, color: accent),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in tags)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: chipBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          tag,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: chipText,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadErrorCard extends StatelessWidget {
  const _LoadErrorCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => AppCard(
    color: Theme.of(context).colorScheme.errorContainer,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          AppIcons.cloudAlert,
          color: Theme.of(context).colorScheme.onErrorContainer,
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Một số dữ liệu chưa tải được',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Các phần đã tải thành công vẫn được giữ lại.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(onPressed: onRetry, child: const Text('Thử lại')),
            ],
          ),
        ),
      ],
    ),
  );
}

class _TodayCalendarButton extends StatelessWidget {
  const _TodayCalendarButton({
    required this.dayNumber,
    required this.onTap,
    super.key,
  });

  final int dayNumber;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: 'Chọn ngày theo dõi',
      child: Semantics(
        button: true,
        label: 'Chọn ngày theo dõi, hôm nay ngày $dayNumber',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(11),
            child: SizedBox(
              width: 40,
              height: 42,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  Container(
                    width: 38,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.14)
                            : const Color(0xFFE2E8F0),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.35 : 0.10,
                          ),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        Container(
                          height: 11,
                          width: double.infinity,
                          color: const Color(0xFFEF4444),
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              '$dayNumber',
                              maxLines: 1,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: const Color(0xFF1E293B),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    height: 1.0,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Left & right binder rings with crisp white hole rim
                  Positioned(
                    top: 1,
                    left: 9,
                    child: _CalendarBinderPin(),
                  ),
                  Positioned(
                    top: 1,
                    right: 9,
                    child: _CalendarBinderPin(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarBinderPin extends StatelessWidget {
  const _CalendarBinderPin();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 7,
      height: 10,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            bottom: 0,
            child: Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Container(
            width: 3.6,
            height: 8.5,
            decoration: BoxDecoration(
              color: const Color(0xFF334155),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ],
      ),
    );
  }
}
