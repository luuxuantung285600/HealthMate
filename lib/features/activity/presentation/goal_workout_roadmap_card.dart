import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/local_date_key.dart';
import '../../../shared/providers/local_clock_provider.dart';
import '../../profile/providers/profile_providers.dart';
import '../../weekly_reflection/providers/weekly_reflection_providers.dart';
import '../models/goal_workout_plan.dart';
import '../models/guided_workout.dart';

class GoalWorkoutRoadmapCard extends ConsumerStatefulWidget {
  const GoalWorkoutRoadmapCard({super.key, required this.workouts});

  final List<GuidedWorkout> workouts;

  @override
  ConsumerState<GoalWorkoutRoadmapCard> createState() =>
      _GoalWorkoutRoadmapCardState();
}

class _GoalWorkoutRoadmapCardState
    extends ConsumerState<GoalWorkoutRoadmapCard> {
  int? _selectedWeekday;

  @override
  Widget build(BuildContext context) {
    if (widget.workouts.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final profile = ref.watch(userProfileProvider).value;
    final now = localDateOnly(ref.watch(localClockProvider));
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    final weekLogs = ref.watch(weeklyLogsProvider(weekStart)).value;
    final loggedWeekdays = <int>{
      for (final a in weekLogs?.activities ?? const []) a.performedAt.toLocal().weekday,
    };

    final roadmap = buildGoalWorkoutRoadmap(
      goal: profile?.healthGoal,
      workouts: widget.workouts,
    );
    final activeWeekday = _selectedWeekday ?? now.weekday;
    final selectedDay = roadmap.dayForWeekday(activeWeekday);

    final cardBg = isDark ? const Color(0xFF15171F) : const Color(0xFFF6F7FB);
    final innerBg = isDark ? const Color(0xFF1E2230) : Colors.white;
    final borderCol = isDark
        ? const Color(0xFF282D3D)
        : const Color(0xFFE5E8F0);
    final titleInk = isDark ? Colors.white : const Color(0xFF111111);
    final mutedInk = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
    final accent = isDark ? const Color(0xFFA78BFA) : const Color(0xFF111111);
    const doneGreen = Color(0xFF10B981);

    return Container(
      key: const ValueKey('goal-workout-roadmap-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      roadmap.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: titleInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      roadmap.subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: mutedInk,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: innerBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: borderCol),
                ),
                child: Text(
                  '${loggedWeekdays.length}/${roadmap.sessionsPerWeek} buổi',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: titleInk,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // 7-day strip (T2..CN)
          Row(
            children: [
              for (final d in roadmap.days)
                Expanded(
                  child: Builder(
                    builder: (_) {
                      final isSelected = d.weekday == activeWeekday;
                      final isDone = loggedWeekdays.contains(d.weekday);
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: InkWell(
                          key: ValueKey('roadmap-day-${d.weekday}'),
                          borderRadius: BorderRadius.circular(12),
                          onTap: () =>
                              setState(() => _selectedWeekday = d.weekday),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected ? accent : innerBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected ? accent : borderCol,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  d.shortLabel,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: isSelected
                                        ? (isDark ? Colors.black : Colors.white)
                                        : mutedInk,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Icon(
                                  isDone
                                      ? AppIcons.circleCheck
                                      : d.isRestDay
                                      ? AppIcons.moon
                                      : AppIcons.workout,
                                  size: 14,
                                  color: isDone
                                      ? doneGreen
                                      : isSelected
                                      ? (isDark ? Colors.black : Colors.white)
                                      : (d.isRestDay ? mutedInk : titleInk),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          // Selected day detail box
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: innerBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderCol),
            ),
            child: selectedDay.isRestDay
                ? Row(
                    children: [
                      Icon(AppIcons.moon, size: 20, color: mutedInk),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${selectedDay.shortLabel} · ${selectedDay.focusLabel}',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: titleInk,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              selectedDay.recoveryTip ??
                                  'Nghỉ ngơi và phục hồi năng lượng.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: mutedInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${selectedDay.shortLabel} · ${selectedDay.focusLabel}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: mutedInk,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              selectedDay.workout!.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: titleInk,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${roadmap.recommendedPace.labelFor(selectedDay.workout!)} · ${workoutTime(roadmap.recommendedPace.totalDuration(selectedDay.workout!))} phút',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: mutedInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        key: const ValueKey('roadmap-start-workout'),
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: isDark ? Colors.black : Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () => context.push(
                          '${AppRoutes.workouts}/${selectedDay.workout!.id}',
                        ),
                        child: const Text(
                          'Tập ngay',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
