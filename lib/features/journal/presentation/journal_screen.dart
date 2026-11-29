import '../../../core/theme/app_icons.dart';
import 'journal_meal_entry.dart';
import 'hourly_meal_timeline.dart';
import '../../../core/theme/home_palette.dart';
import '../../../shared/providers/local_clock_provider.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/router/app_routes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/config/app_feature_flags.dart';
import '../../../core/utils/local_date_key.dart';
import '../../../core/widgets/feature_page.dart';
import '../../../core/widgets/confirmed_save.dart';
import '../../auth/providers/auth_providers.dart';
import '../../activity/models/activity_log.dart';
import '../../activity/presentation/activity_log_dialog.dart';
import '../../activity/presentation/activity_log_section.dart';
import '../../activity/providers/activity_providers.dart';
import '../../nutrition/presentation/meal_form_dialog.dart';
import '../../nutrition/models/nutrition_models.dart';
import '../../nutrition/presentation/meal_log_section.dart';
import '../../nutrition/providers/nutrition_providers.dart';
import '../../water/models/water_log.dart';
import '../../water/presentation/water_log_dialog.dart';
import '../../water/presentation/water_log_section.dart';
import '../../water/providers/water_providers.dart';
import '../../water/presentation/quick_water_entry.dart';
import '../providers/journal_date_provider.dart';
import '../providers/journal_quick_action_provider.dart';
import 'journal_date_selector.dart';
import 'journal_nutrition_overview.dart';
import '../../../core/widgets/details_disclosure.dart';
import '../../reports/presentation/day_review_controls.dart';
import '../../food_library/presentation/food_nutrition_text.dart';
import '../../profile/providers/profile_providers.dart';
import '../../wellness/models/meal_plan_suggestion.dart';
import 'delete_journal_entry_dialog.dart';

class JournalScreen extends ConsumerStatefulWidget {
  const JournalScreen({super.key});

  @override
  ConsumerState<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends ConsumerState<JournalScreen> {
  bool _deleteOpen = false;

  DateTime _timeOnSelectedDate(DateTime selectedDate, {DateTime? source}) {
    final time = (source ?? ref.read(currentLocalTimeProvider)()).toLocal();
    return DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      time.hour,
      time.minute,
    );
  }

  Future<void> _quickAddWater(
    BuildContext context,
    WidgetRef ref,
    DateTime selectedDate,
    int amountMl,
  ) async {
    await addQuickWater(
      context,
      ref,
      WaterLogDraft(
        amountMl: amountMl,
        consumedAt: _timeOnSelectedDate(selectedDate),
      ),
    );
  }

  Future<void> _scanFood(
    BuildContext context,
    WidgetRef ref,
    List<FoodCatalogItem> catalog,
    DateTime selectedDate,
  ) async {
    if (!ref.read(appFeatureFlagsProvider).foodScannerEnabled) return;
    await openJournalMealForm(
      context,
      ref,
      catalog,
      initialEntryMode: MealEntryMode.photo,
      initialConsumedAt: _timeOnSelectedDate(selectedDate),
    );
  }

  Future<void> _delete(
    BuildContext context,
    String? ownerUid,
    MealLog meal,
  ) => _confirmDelete(
    context,
    ownerUid,
    'Xóa bữa ăn?',
    '${meal.type.label} · ${_entryTime(meal.consumedAt)}\n'
        '${meal.items.map((item) => '${item.name} · ${snapshotQuantityLabel(item)}').join('\n')}',
    () => ref.read(nutritionControllerProvider.notifier).deleteMeal(meal.id),
    'Đã xóa bữa ăn.',
  );

  String _entryTime(DateTime time) =>
      DateFormat('dd/MM/yyyy · HH:mm', 'vi').format(time.toLocal());

  Future<void> _openWaterForm(
    BuildContext context,
    WidgetRef ref,
    DateTime selectedDate, {
    WaterLog? log,
  }) async {
    final uid = ref.read(authSessionProvider).value?.uid;
    final draft = await showDialog<WaterLogDraft>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AccountBoundDialog(
        child: WaterLogDialog(
          selectedDate: selectedDate,
          log: log,
          onSave: (draft) {
            if (!context.mounted ||
                ref.read(authSessionProvider).value?.uid != uid) {
              return Future.value(false);
            }
            final controller = ref.read(waterControllerProvider.notifier);
            return log == null
                ? controller.add(draft)
                : controller.update(log.id, draft);
          },
        ),
      ),
    );
    if (draft == null ||
        !context.mounted ||
        ref.read(authSessionProvider).value?.uid != uid) {
      return;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            log == null ? 'Đã ghi nước uống.' : 'Đã cập nhật nước uống.',
          ),
        ),
      );
    }
  }

  Future<void> _openActivityForm(
    BuildContext context,
    WidgetRef ref,
    DateTime selectedDate, {
    ActivityLog? log,
  }) async {
    final uid = ref.read(authSessionProvider).value?.uid;
    final draft = await showDialog<ActivityLogDraft>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AccountBoundDialog(
        child: ActivityLogDialog(
          selectedDate: selectedDate,
          log: log,
          onSave: (draft) {
            if (!context.mounted ||
                ref.read(authSessionProvider).value?.uid != uid) {
              return Future.value(false);
            }
            final controller = ref.read(activityControllerProvider.notifier);
            return log == null
                ? controller.add(draft)
                : controller.update(log.id, draft);
          },
        ),
      ),
    );
    if (draft == null ||
        !context.mounted ||
        ref.read(authSessionProvider).value?.uid != uid) {
      return;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            log == null ? 'Đã ghi hoạt động.' : 'Đã cập nhật hoạt động.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    String? ownerUid,
    String title,
    String details,
    Future<bool> Function() action,
    String successMessage,
  ) async {
    bool current() =>
        mounted &&
        ownerUid != null &&
        ref.read(authSessionProvider).value?.uid == ownerUid &&
        ref.read(authRepositoryProvider).currentUid == ownerUid;
    if (_deleteOpen || !current()) return;
    _deleteOpen = true;
    try {
      final deleted = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AccountBoundDialog(
          child: DeleteJournalEntryDialog(
            title: title,
            details: details,
            onDelete: () => current() ? action() : Future.value(false),
          ),
        ),
      );
      if (deleted == true && current() && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } finally {
      _deleteOpen = false;
    }
  }

  Future<void> _pickJournalDate(
    BuildContext context,
    WidgetRef ref,
    DateTime selectedDate,
  ) async {
    final date = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: ref.read(currentLocalTimeProvider)(),
      helpText: 'Ngày nhật ký',
    );
    if (date != null) ref.read(journalDateProvider.notifier).select(date);
  }

  Future<void> _openQuickAction(
    BuildContext context,
    WidgetRef ref,
    JournalQuickAction action,
    List<FoodCatalogItem> catalog,
    DateTime selectedDate,
  ) async {
    switch (action) {
      case JournalQuickAction.addMeal:
        await openJournalMealForm(
          context,
          ref,
          catalog,
          initialConsumedAt: _timeOnSelectedDate(selectedDate),
        );
      case JournalQuickAction.scanFood:
        await _scanFood(context, ref, catalog, selectedDate);
      case JournalQuickAction.scanBarcode:
        await openJournalMealForm(
          context,
          ref,
          catalog,
          initialEntryMode: MealEntryMode.manual,
          initialConsumedAt: _timeOnSelectedDate(selectedDate),
        );
      case JournalQuickAction.addWater:
        await _openWaterForm(context, ref, selectedDate);
      case JournalQuickAction.addActivity:
        await _openActivityForm(context, ref, selectedDate);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!TickerMode.valuesOf(context).enabled) return const SizedBox.shrink();
    // Capture the owner in menu callbacks; a menu opened by A can outlive the
    // rebuild for B before its delete item is selected.
    final ownerUid = ref.watch(authSessionProvider.select((s) => s.value?.uid));
    final selectedDate = ref.watch(journalDateProvider);
    final catalogState = ref.watch(foodCatalogProvider);
    final mealsState = ref.watch(mealLogsProvider(selectedDate));
    final action = ref.watch(nutritionControllerProvider);
    final dateKey = localDateKey(selectedDate);
    final waterState = ref.watch(waterLogsProvider(dateKey));
    final waterAction = ref.watch(waterControllerProvider);
    final activityState = ref.watch(activityLogsProvider(dateKey));
    final activityAction = ref.watch(activityControllerProvider);
    final catalog = catalogState.value ?? const <FoodCatalogItem>[];
    final meals = mealsState.value ?? const <MealLog>[];
    ref.listen<JournalQuickAction?>(journalQuickActionProvider, (
      previous,
      next,
    ) {
      if (next == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        final action = ref.read(journalQuickActionProvider.notifier).take();
        if (action == null) return;
        _openQuickAction(context, ref, action, catalog, selectedDate);
      });
    });

    final page = FeaturePage(
      contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      headerGap: 19,
      showProfileAvatar: true,
      key: const ValueKey('journal-screen'),
      title: 'Nhật ký',
      headerAction: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: const ValueKey('open-meal-drafts'),
            tooltip: 'Bản nháp bữa ăn',
            onPressed: () => openJournalMealForm(
              context,
              ref,
              catalog,
              initialConsumedAt: _timeOnSelectedDate(selectedDate),
            ),
            style: IconButton.styleFrom(
              backgroundColor: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF1F222E)
                  : const Color(0xFFEFEFF4),
              foregroundColor: Theme.of(context).colorScheme.onSurface,
              minimumSize: const Size(40, 40),
              fixedSize: const Size(40, 40),
              padding: EdgeInsets.zero,
              shape: const CircleBorder(),
            ),
            icon: const Icon(AppIcons.filePenLine, size: 19),
          ),
          const SizedBox(width: 8),
          IconButton(
            key: const ValueKey('journal-add-meal'),
            tooltip: 'Thêm bữa ăn',
            onPressed: action.isLoading
                ? null
                : () => openJournalMealForm(
                    context,
                    ref,
                    catalog,
                    initialConsumedAt: _timeOnSelectedDate(selectedDate),
                  ),
            style: IconButton.styleFrom(
              backgroundColor: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF8B5CF6)
                  : const Color(0xFF7C4DFF),
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 48),
              fixedSize: const Size(48, 48),
              padding: EdgeInsets.zero,
              shape: const CircleBorder(),
            ),
            icon: const Icon(AppIcons.plusBold, size: 20),
          ),
        ],
      ),
      subtitle: '',
      compactHeader: true,
      children: [
        JournalDateSelector(
          date: selectedDate,
          onPrevious: ref.read(journalDateProvider.notifier).previousDay,
          onNext:
              selectedDate.isBefore(
                localDateOnly(ref.watch(localClockProvider)),
              )
              ? ref.read(journalDateProvider.notifier).nextDay
              : null,
          onPick: () => _pickJournalDate(context, ref, selectedDate),
        ),
        if (!DateUtils.isSameDay(selectedDate, ref.watch(localClockProvider)))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Ghi cho ngày ${DateFormat('dd/MM/yyyy').format(selectedDate)}',
              key: const ValueKey('journal-entry-date'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        if (action.isLoading ||
            waterAction.isLoading ||
            activityAction.isLoading)
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text('Đang lưu thay đổi…'),
          ),
        JournalNutritionOverview(
          day: selectedDate,
          meals: mealsState,
          compact: true,
        ),
        const SizedBox(height: AppSpacing.sm),
        Builder(
          builder: (ctx) {
            final theme = Theme.of(ctx);
            final isDark = theme.brightness == Brightness.dark;
            final profile = ref.watch(userProfileProvider).value;
            final strategy = GoalMealStrategy.forGoal(profile?.healthGoal);
            final accent = isDark
                ? const Color(0xFFA78BFA)
                : const Color(0xFF7C4DFF);
            return InkWell(
              key: const ValueKey('open-goal-meal-plan'),
              borderRadius: BorderRadius.circular(18),
              onTap: () => ctx.push('${AppRoutes.wellness}?tab=1'),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF171A24) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF282D3D)
                        : const Color(0xFFE6E8F0),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(AppIcons.utensils, color: accent, size: 19),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strategy.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            strategy.badge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      AppIcons.chevronRight,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        MealLogSection(
          // Recreate menu states when the owner changes. PopupMenuButton reads
          // its current widget callback when an already-open menu completes.
          key: ValueKey(('meals', ownerUid)),
          compact: true,
          onOpenDrafts: () => openJournalMealForm(
            context,
            ref,
            catalog,
            initialConsumedAt: _timeOnSelectedDate(selectedDate),
          ),
          timeline: HourlyMealTimeline(
            day: selectedDate,
            now: ref.watch(localClockProvider),
            meals: meals,
            onAdd: action.isLoading
                ? null
                : (time) => openJournalMealForm(
                    context,
                    ref,
                    catalog,
                    initialConsumedAt: time,
                  ),
            onEdit: (meal) =>
                openJournalMealForm(context, ref, catalog, meal: meal),
            onDuplicate: (meal) => openJournalMealForm(
              context,
              ref,
              catalog,
              initialConsumedAt: _timeOnSelectedDate(
                selectedDate,
                source: meal.consumedAt,
              ),
              duplicateFrom: meal,
            ),
            onDelete: (meal) => _delete(context, ownerUid, meal),
          ),
          showScanner: ref.watch(appFeatureFlagsProvider).foodScannerEnabled,
          catalogState: catalogState,
          mealsState: mealsState,
          catalog: catalog,
          meals: meals,
          action: action,
          onAdd: action.isLoading
              ? null
              : () => openJournalMealForm(
                  context,
                  ref,
                  catalog,
                  initialConsumedAt: _timeOnSelectedDate(selectedDate),
                ),
          onScan: action.isLoading
              ? null
              : () => _scanFood(context, ref, catalog, selectedDate),
          onEdit: (meal) =>
              openJournalMealForm(context, ref, catalog, meal: meal),
          onDuplicate: (meal) => openJournalMealForm(
            context,
            ref,
            catalog,
            initialConsumedAt: _timeOnSelectedDate(
              selectedDate,
              source: meal.consumedAt,
            ),
            duplicateFrom: meal,
          ),
          onDelete: (meal) => _delete(context, ownerUid, meal),
          onRetry: () {
            ref.invalidate(foodCatalogProvider);
            ref.invalidate(mealLogsProvider(selectedDate));
          },
          onDismissError: ref
              .read(nutritionControllerProvider.notifier)
              .clearError,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('open-day-review'),
            onPressed: () => openDayReview(context, selectedDate),
            icon: const Icon(AppIcons.clipboardCheck),
            label: const Text('Hoàn tất nhật ký'),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        WaterLogSection(
          key: ValueKey(('water', ownerUid)),
          state: waterState,
          action: waterAction,
          onAdd: () => _openWaterForm(context, ref, selectedDate),
          onQuickAdd: (amount) =>
              _quickAddWater(context, ref, selectedDate, amount),
          onEdit: (log) => _openWaterForm(context, ref, selectedDate, log: log),
          onDelete: (log) => _confirmDelete(
            context,
            ownerUid,
            'Xóa lần uống nước?',
            '${NumberFormat.decimalPattern('vi').format(log.amountMl)} ml · ${_entryTime(log.consumedAt)}',
            () => ref.read(waterControllerProvider.notifier).delete(log.id),
            'Đã xóa lần uống nước.',
          ),
          onRetry: () => ref.invalidate(waterLogsProvider(dateKey)),
          onDismissError: ref.read(waterControllerProvider.notifier).clearError,
        ),
        const SizedBox(height: AppSpacing.md),
        DetailsDisclosure(
          key: const ValueKey('journal-activity-details'),
          title: 'Vận động',
          builder: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton.icon(
                key: const ValueKey('journal-open-workouts'),
                onPressed: () => context.push(AppRoutes.workouts),
                icon: const Icon(AppIcons.circlePlay),
                label: const Text('Tập theo hướng dẫn'),
              ),
              ActivityLogSection(
                key: ValueKey(('activity', ownerUid)),
                state: activityState,
                action: activityAction,
                onAdd: () => _openActivityForm(context, ref, selectedDate),
                onEdit: (log) =>
                    _openActivityForm(context, ref, selectedDate, log: log),
                onDelete: (log) => _confirmDelete(
                  context,
                  ownerUid,
                  'Xóa hoạt động?',
                  '${log.type.label} · ${log.durationMinutes} phút\n${_entryTime(log.performedAt)}',
                  () => ref
                      .read(activityControllerProvider.notifier)
                      .delete(log.id),
                  'Đã xóa hoạt động.',
                ),
                onRetry: () => ref.invalidate(activityLogsProvider(dateKey)),
                onDismissError: ref
                    .read(activityControllerProvider.notifier)
                    .clearError,
              ),
            ],
          ),
        ),
      ],
    );
    return Theme(
      data: HomePalette.of(context),
      child: Material(color: HomePalette.background(context), child: page),
    );
  }
}
