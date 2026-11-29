import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_feature_visuals.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/local_date_key.dart';
import '../../../core/widgets/feature_icon_badge.dart';
import '../../../core/widgets/feature_page.dart';
import '../../../core/widgets/recorded_sparkline.dart';
import '../../../core/widgets/reference_shortcuts.dart';
import '../../../core/widgets/tracking_page.dart';
import '../../../shared/providers/local_clock_provider.dart';
import '../../activity/models/activity_log.dart';
import '../../activity/providers/activity_providers.dart';
import '../../journal/providers/journal_date_provider.dart';
import '../../water/models/water_log.dart';
import '../../water/providers/water_providers.dart';
import '../providers/wellness_providers.dart';

class WellnessHub extends ConsumerWidget {
  const WellnessHub({required this.onOpen, super.key});
  final ValueChanged<int> onOpen;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!TickerMode.valuesOf(context).enabled) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final today = localDateOnly(ref.watch(localClockProvider));
    final date = localDateKey(today);
    final steps = ref.watch(stepHistoryProvider);
    final sleep = ref.watch(sleepHistoryProvider);
    final active = ref.watch(sleepStartProvider);
    final water = ref.watch(waterLogsProvider(date));
    final activity = ref.watch(activityLogsProvider(date));
    final format = NumberFormat.decimalPattern('vi');
    final step = !steps.isLoading && !steps.hasError
        ? steps.value?.where((s) => s.day == date).firstOrNull
        : null;
    final lastSleep = !sleep.isLoading && !sleep.hasError
        ? sleep.value
              ?.where((s) => !s.end.isAfter(today.add(const Duration(days: 1))))
              .fold<Duration?>(null, (value, s) => value ?? s.duration)
        : null;
    String stateLabel(AsyncValue<Object?> state, String empty) => state.hasError
        ? 'Chưa tải được'
        : state.isLoading
        ? 'Đang tải…'
        : empty;
    void journal() {
      ref.read(journalDateProvider.notifier).select(today);
      context.go(AppRoutes.journal);
    }

    final waterMl = totalWaterMl(water.value ?? const <WaterLog>[]);
    final activityMins = totalActivityMinutes(
      activity.value ?? const <ActivityLog>[],
    );

    final tiles = <Widget>[
      HabitMetricCard(
        minHeight: 176,
        key: const ValueKey('hub-steps'),
        title: 'Bước chân',
        art: 'steps',
        value: step == null ? '—' : format.format(step.steps),
        subtitle: stateLabel(
          steps,
          step == null ? 'Chưa đồng bộ' : 'bước hôm nay',
        ),
        onTap: () => onOpen(2),
        chart: RecordedSparkline(
          values:
              steps.value?.reversed.map((s) => s.steps.toDouble()).toList() ??
              [],
          color: AppFeatureVisual.steps.foreground(brightness),
          bars: true,
        ),
      ),
      HabitMetricCard(
        minHeight: 176,
        key: const ValueKey('hub-sleep'),
        title: 'Giấc ngủ',
        art: 'moon',
        value: !active.hasError && !active.isLoading && active.value != null
            ? 'Đang ngủ'
            : lastSleep == null
            ? '—'
            : '${lastSleep.inHours}g ${lastSleep.inMinutes % 60}p',
        subtitle: active.hasError
            ? 'Chưa tải được'
            : stateLabel(
                sleep,
                lastSleep == null ? 'Chưa ghi nhận' : 'giấc gần nhất',
              ),
        onTap: () => onOpen(3),
        chart: RecordedSparkline(
          values:
              sleep.value?.reversed
                  .map((s) => s.duration.inMinutes / 60)
                  .toList() ??
              [],
          color: AppFeatureVisual.sleep.foreground(brightness),
          bars: true,
        ),
      ),
      HabitMetricCard(
        minHeight: 176,
        title: 'Nước uống',
        art: 'water',
        value:
            water.isLoading || water.hasError || (water.value?.isEmpty ?? true)
            ? '—'
            : format.format(waterMl),
        subtitle: stateLabel(
          water,
          (water.value?.isEmpty ?? true) ? 'Chưa ghi hôm nay' : 'ml hôm nay',
        ),
        onTap: journal,
        progress: (water.value?.isEmpty ?? true)
            ? 0
            : (waterMl / 2000).clamp(0.0, 1.0),
      ),
      HabitMetricCard(
        minHeight: 176,
        title: 'Vận động',
        art: 'activity',
        value:
            activity.isLoading ||
                activity.hasError ||
                (activity.value?.isEmpty ?? true)
            ? '—'
            : format.format(activityMins),
        subtitle: stateLabel(
          activity,
          (activity.value?.isEmpty ?? true)
              ? 'Chưa ghi hôm nay'
              : 'phút hôm nay',
        ),
        onTap: journal,
        progress: (activity.value?.isEmpty ?? true)
            ? 0
            : (activityMins / 30).clamp(0.0, 1.0),
      ),
    ];
    return TrackingPage(
      key: const ValueKey('wellness-hub'),
      headerHeight: 88,
      showProfileAvatar: !context.canPop(),
      header: Row(
        children: [
          if (context.canPop())
            BackButton(
              key: const ValueKey('wellness-back'),
              onPressed: () => context.pop(),
            ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Thói quen của bạn',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  DateFormat('EEEE, dd/MM', 'vi').format(today),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final columns =
                c.maxWidth < 300 ||
                    MediaQuery.textScalerOf(context).scale(1) > 1.4
                ? 1
                : 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final tile in tiles)
                  SizedBox(
                    width: (c.maxWidth - 12 * (columns - 1)) / columns,
                    child: tile,
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        Text(
          'Thói quen & kế hoạch',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        ReferenceShortcuts(
          entries: [
            (
              label: 'Tập luyện',
              art: 'activity',
              key: const ValueKey('hub-open-workouts'),
              onTap: () => context.push(AppRoutes.workouts),
            ),
            (
              label: 'Nhắc bữa',
              art: 'sun',
              key: const ValueKey('hub-open-0'),
              onTap: () => onOpen(0),
            ),
            (
              label: 'Thực đơn',
              art: 'food',
              key: const ValueKey('hub-open-1'),
              onTap: () => onOpen(1),
            ),
            (
              label: 'Dưỡng chất',
              art: 'heart',
              key: const ValueKey('hub-open-4'),
              onTap: () => onOpen(4),
            ),
            (
              label: 'Cân nặng',
              art: 'weight',
              key: const ValueKey('hub-open-5'),
              onTap: () => onOpen(5),
            ),
            (
              label: 'Mục tiêu',
              art: 'flag',
              key: null,
              onTap: () => context.go(AppRoutes.quest),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const HealthDisclaimer(),
      ],
    );
  }
}

class HabitMetricCard extends StatelessWidget {
  const HabitMetricCard({
    required this.title,
    required this.art,
    required this.value,
    required this.subtitle,
    required this.onTap,
    this.chart,
    this.progress,
    this.minHeight = 176,
    super.key,
  });
  final String title, art, value, subtitle;
  final VoidCallback onTap;
  final Widget? chart;
  final double? progress;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final isDark = brightness == Brightness.dark;
    final visual = AppFeatureVisual.fromArtwork(art);
    final accent = visual.foreground(brightness);
    final cardBg = isDark ? const Color(0xFF191826) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.06);

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Material(
        color: cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    FeatureIconBadge(visual, size: 36),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Icon(
                      AppIcons.chevronRight,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.6,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontSize: 26,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (chart != null)
                  chart!
                else
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: (progress ?? 0).clamp(0.0, 1.0),
                      minHeight: 5,
                      backgroundColor: accent.withValues(
                        alpha: isDark ? 0.16 : 0.12,
                      ),
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
