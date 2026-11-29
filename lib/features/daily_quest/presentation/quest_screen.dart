import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/config/managed_content.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_feature_visuals.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/local_date_key.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/confirmed_save.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/feature_icon_badge.dart';
import '../../../core/widgets/feature_page.dart';
import '../../activity/providers/activity_providers.dart';
import '../../auth/providers/auth_providers.dart';
import '../../goals/models/goal_failure.dart';
import '../../goals/models/tracking_goal.dart';
import '../../goals/presentation/goal_form_dialog.dart';
import '../../goals/providers/goals_providers.dart';
import '../../nutrition/providers/nutrition_providers.dart';
import '../../profile/providers/profile_providers.dart';
import '../../water/providers/water_providers.dart';
import '../models/daily_quest.dart';

const _waoQuestPurpleDark = Color(0xFFA97DFF);
const _waoQuestPurpleLight = Color(0xFF7C4DFF);

Color _questCardBg(ThemeData theme) => theme.brightness == Brightness.dark
    ? const Color(0xFF191826)
    : Colors.white;

Color _questCardBorder(ThemeData theme) => theme.brightness == Brightness.dark
    ? Colors.white.withValues(alpha: 0.06)
    : Colors.black.withValues(alpha: 0.06);

Color _questPillBg(ThemeData theme) => theme.brightness == Brightness.dark
    ? const Color(0xFF252336)
    : const Color(0xFFF3F4F9);

class QuestScreen extends ConsumerWidget {
  const QuestScreen({super.key});

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    DateTime today, {
    TrackingGoal? goal,
  }) async {
    final metrics = ref.read(latestBodyMetricProvider(today)).value;
    final uid = ref.read(authSessionProvider).value?.uid;
    final id = goal?.id ?? ref.read(goalsRepositoryProvider).newGoalId();
    await showDialog<GoalDraft>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AccountBoundDialog(
        child: GoalFormDialog(
          today: today,
          goal: goal,
          errorMessage: () => context.mounted
              ? ref.read(goalActionsProvider).error?.toString()
              : null,
          currentWeightKg: metrics == null || metrics.isEmpty
              ? null
              : metrics.first.weightKg,
          onSave: (draft) =>
              !context.mounted ||
                  ref.read(authSessionProvider).value?.uid != uid
              ? Future.value(false)
              : ref
                    .read(goalActionsProvider.notifier)
                    .save(draft, id: id, create: goal == null),
        ),
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    TrackingGoal goal,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa mục tiêu?'),
        content: const Text('Nhật ký đã ghi và nhiệm vụ hôm nay vẫn được giữ.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await ref.read(goalActionsProvider.notifier).delete(goal.id);
    }
  }

  void _showInfoDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Về Nhịp khỏe mỗi ngày'),
        content: Text(
          'Mục tiêu do bạn tự chọn; ghi nhận thiếu không có nghĩa là bạn chưa ăn, chưa uống hoặc chưa vận động.\n\n'
          'Gợi ý được giữ nguyên trong ngày theo múi giờ thiết bị (${DateTime.now().timeZoneName}). '
          'Hoàn thành là xác nhận của bạn, không tự tạo nhật ký. Bỏ qua không bị trừ điểm.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Đã hiểu'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!TickerMode.valuesOf(context).enabled) return const SizedBox.shrink();
    final today = ref.watch(goalsTodayProvider);
    final key = localDateKey(today);
    final goals = ref.watch(goalsProvider);
    final quest = ref.watch(dailyQuestProvider(key));
    final setup = ref.watch(questSetupProvider(today));
    final action = ref.watch(goalActionsProvider);
    final meals = ref.watch(mealLogsProvider(today));
    final water = ref.watch(waterLogsProvider(key));
    final activity = ref.watch(activityLogsProvider(key));
    final metrics = ref.watch(latestBodyMetricProvider(today));
    final sources = [meals, water, activity, metrics];
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final purple = isDark ? _waoQuestPurpleDark : _waoQuestPurpleLight;

    AsyncValue<Object?> sourceFor(GoalType type) => switch (type) {
      GoalType.meals => meals,
      GoalType.water => water,
      GoalType.activity => activity,
      GoalType.weight => metrics,
    };
    void retrySources() {
      if (goals.hasError || goals.isLoading) ref.invalidate(goalsProvider);
      if (meals.hasError || meals.isLoading) {
        ref.invalidate(mealLogsProvider(today));
      }
      if (water.hasError || water.isLoading) {
        ref.invalidate(waterLogsProvider(key));
      }
      if (activity.hasError || activity.isLoading) {
        ref.invalidate(activityLogsProvider(key));
      }
      if (metrics.hasError) ref.invalidate(latestBodyMetricProvider(today));
    }

    return FeaturePage(
      showProfileAvatar: true,
      title: 'Nhịp khỏe mỗi ngày',
      subtitle: DateFormat('EEEE, dd/MM/yyyy', 'vi').format(today),
      headerAction: IconButton(
        tooltip: 'Thông tin nhiệm vụ',
        onPressed: () => _showInfoDialog(context),
        icon: Icon(
          AppIcons.info,
          size: 20,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      children: [
        if (action.hasError) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.errorContainer.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Chưa thể hoàn tất thao tác. Kiểm tra mạng và thử lại.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: ref.read(goalActionsProvider.notifier).clearError,
                  child: const Text('Đóng'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (quest.hasError || setup.hasError)
          _RetryCard(
            message:
                'Chưa thể tải hoặc tạo nhiệm vụ.'
                '${setup.error is GoalFailure ? '\n${(setup.error as GoalFailure).message}' : ''}',
            onRetry: () {
              retrySources();
              ref.invalidate(managedContentProvider('quest_templates'));
              ref.invalidate(dailyQuestProvider(key));
              ref.invalidate(questSetupProvider(today));
            },
          )
        else if (quest.value != null)
          _QuestCard(
            quest: quest.value!,
            busy: action.isLoading,
            onFinish: (status) =>
                ref.read(goalActionsProvider.notifier).finish(key, status),
            onJournal: () => context.go(AppRoutes.journal),
          )
        else if (setup.isLoading || quest.isLoading)
          const AppCard(child: Center(child: CircularProgressIndicator()))
        else
          _RetryCard(
            message: 'Chưa có nhiệm vụ hôm nay.',
            onRetry: () => ref.invalidate(questSetupProvider(today)),
          ),
        const SizedBox(height: 24),
        if (sources.any((source) => source.hasError))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TextButton(
              onPressed: retrySources,
              child: const Text('Tải lại nhật ký để tính tiến độ'),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                'Mục tiêu của bạn',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            FilledButton.icon(
              key: const ValueKey('add-goal'),
              onPressed: action.isLoading
                  ? null
                  : () => _edit(context, ref, today),
              style: FilledButton.styleFrom(
                backgroundColor: purple,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(AppIcons.plus, size: 16),
              label: const Text(
                'Thêm mục tiêu',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        goals.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => _RetryCard(
            message: 'Chưa thể tải mục tiêu.',
            onRetry: () => ref.invalidate(goalsProvider),
          ),
          data: (items) => items.isEmpty
              ? const EmptyState(
                  icon: AppIcons.goals,
                  title: 'Chưa có mục tiêu định lượng',
                  description:
                      'Bấm Thêm mục tiêu để đặt chỉ tiêu hằng ngày bạn muốn theo dõi.',
                )
              : Column(
                  children: [
                    for (final goal in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _GoalCard(
                          goal: goal,
                          busy: action.isLoading,
                          loading: sourceFor(goal.draft.type).isLoading,
                          hasError: sourceFor(goal.draft.type).hasError,
                          progress:
                              sourceFor(goal.draft.type).isLoading ||
                                  sourceFor(goal.draft.type).hasError
                              ? null
                              : goalProgress(
                                  goal,
                                  today,
                                  meals: meals.value ?? [],
                                  water: water.value ?? [],
                                  activities: activity.value ?? [],
                                  metrics: metrics.value ?? [],
                                ),
                          onEdit: () => _edit(context, ref, today, goal: goal),
                          onDelete: () => _delete(context, ref, goal),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _QuestCard extends StatelessWidget {
  const _QuestCard({
    required this.quest,
    required this.busy,
    required this.onFinish,
    required this.onJournal,
  });
  final DailyQuest quest;
  final bool busy;
  final ValueChanged<QuestStatus> onFinish;
  final VoidCallback onJournal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final purple = isDark ? _waoQuestPurpleDark : _waoQuestPurpleLight;
    final statusColor = switch (quest.status) {
      QuestStatus.completed => AppFeatureVisual.premium.foreground(
        theme.brightness,
      ),
      QuestStatus.skipped => theme.colorScheme.onSurfaceVariant,
      QuestStatus.available => purple,
    };

    return Container(
      key: const ValueKey('daily-quest'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _questCardBg(theme),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: purple.withValues(alpha: isDark ? 0.30 : 0.22),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            purple.withValues(alpha: isDark ? 0.14 : 0.08),
            _questCardBg(theme),
          ],
          stops: const [0.0, 0.55],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: purple.withValues(alpha: isDark ? 0.22 : 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(AppIcons.quest, size: 19, color: purple),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'HÔM NAY',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: purple,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '${NumberFormat('0.#', 'vi').format(quest.targetValue)} ${quest.unit} · ${quest.status.label}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            quest.title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            quest.description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: _questPillBg(theme),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(AppIcons.lightbulb, size: 16, color: purple),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    quest.reason,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (quest.status == QuestStatus.available) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: FilledButton(
                key: const ValueKey('complete-quest'),
                onPressed: busy ? null : () => onFinish(QuestStatus.completed),
                style: FilledButton.styleFrom(
                  backgroundColor: purple,
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  'Tôi đã hoàn thành',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onJournal,
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                      side: BorderSide(color: _questCardBorder(theme)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Mở nhật ký'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextButton(
                    key: const ValueKey('skip-quest'),
                    onPressed: busy
                        ? null
                        : () => onFinish(QuestStatus.skipped),
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.onSurfaceVariant,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Bỏ qua hôm nay'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goal,
    required this.busy,
    required this.loading,
    required this.hasError,
    required this.progress,
    required this.onEdit,
    required this.onDelete,
  });
  final TrackingGoal goal;
  final bool busy, loading, hasError;
  final GoalProgress? progress;
  final VoidCallback onEdit, onDelete;

  AppFeatureVisual _visualFor(GoalType type) => switch (type) {
    GoalType.meals => AppFeatureVisual.nutrition,
    GoalType.water => AppFeatureVisual.water,
    GoalType.activity => AppFeatureVisual.workout,
    GoalType.weight => AppFeatureVisual.weight,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final d = goal.draft;
    final visual = _visualFor(d.type);
    final accent = visual.foreground(theme.brightness);
    final number = NumberFormat('0.#', 'vi');
    final date = DateFormat('dd/MM');
    final current = progress?.value;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _questCardBg(theme),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _questCardBorder(theme)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              FeatureIconBadge(visual, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.type.label,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${number.format(d.targetValue)} ${d.type.unit}${d.type == GoalType.weight ? '' : '/ngày'} · ${date.format(d.startDate)} – ${date.format(d.endDate)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  d.status.label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (d.baselineWeightKg != null) ...[
            const SizedBox(height: 8),
            Text(
              'Ban đầu: ${number.format(d.baselineWeightKg)} kg',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (d.status == GoalStatus.active) ...[
            const SizedBox(height: 14),
            if (loading)
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: const LinearProgressIndicator(minHeight: 6),
              )
            else if (hasError)
              Text(
                'Chưa tải đủ dữ liệu để tính tiến độ.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else ...[
              Text(
                current == null
                    ? progress!.label
                    : '${number.format(current)} ${d.type.unit} · ${progress!.label}',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (progress?.fraction != null) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: progress!.fraction!.clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: accent.withValues(
                      alpha: isDark ? 0.16 : 0.12,
                    ),
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                ),
              ],
            ],
          ],
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: busy ? null : onEdit,
                child: const Text('Chỉnh sửa'),
              ),
              TextButton(
                onPressed: busy ? null : onDelete,
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                child: const Text('Xóa mục tiêu'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RetryCard extends StatelessWidget {
  const _RetryCard({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      children: [
        Text(message),
        const SizedBox(height: AppSpacing.sm),
        TextButton(onPressed: onRetry, child: const Text('Thử lại')),
      ],
    ),
  );
}
