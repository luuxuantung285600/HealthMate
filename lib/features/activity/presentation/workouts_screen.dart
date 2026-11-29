import 'package:intl/intl.dart';

import '../../../core/config/managed_content.dart';
import '../../../core/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/utils/local_date_key.dart';
import '../../../shared/providers/local_clock_provider.dart';
import '../models/activity_energy.dart';
import '../models/activity_log.dart';
import '../models/goal_workout_plan.dart';
import '../models/guided_workout.dart';
import '../providers/activity_providers.dart';
import '../providers/managed_workout_providers.dart';
import '../providers/workout_exercise_provider.dart';
import '../../profile/providers/profile_providers.dart';
import '../../weekly_reflection/models/weekly_reflection.dart';
import '../../weekly_reflection/providers/weekly_reflection_providers.dart';
import 'activity_log_dialog.dart';
import 'exercise_gif_preview.dart';
import 'goal_workout_roadmap_card.dart';
import 'movement_media_preview.dart';
import 'exercise_library_screen.dart';
import 'workout_ui.dart';

class WorkoutsScreen extends StatefulWidget {
  const WorkoutsScreen({super.key});
  @override
  State<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends State<WorkoutsScreen> {
  // Default to the All-in-one Workouts hub ("Buổi tập") instead of the raw
  // exercise dictionary, matching modern fitness apps.
  bool _showSessions = true;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Offstage(
        offstage: _showSessions,
        child: TickerMode(
          enabled: !_showSessions,
          child: ExerciseLibraryScreen(
            onOpenWorkouts: () => setState(() => _showSessions = true),
          ),
        ),
      ),
      if (_showSessions)
        _TimedWorkouts(onLibrary: () => setState(() => _showSessions = false)),
    ],
  );
}

class _TimedWorkouts extends ConsumerStatefulWidget {
  const _TimedWorkouts({required this.onLibrary});
  final VoidCallback onLibrary;
  @override
  ConsumerState<_TimedWorkouts> createState() => _TimedWorkoutsState();
}

class _TimedWorkoutsState extends ConsumerState<_TimedWorkouts> {
  final _search = TextEditingController();
  String? _filter;
  bool _savedOnly = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openQuickLog({
    required DateTime today,
    required DateTime currentWeekStart,
    ActivityType? initialType,
    String? initialNote,
  }) async {
    final draft = await showDialog<ActivityLogDraft>(
      context: context,
      builder: (_) => ActivityLogDialog(
        selectedDate: today,
        initialType: initialType,
        initialNote: initialNote,
      ),
    );
    if (draft == null || !mounted) return;
    final ok = await ref.read(activityControllerProvider.notifier).add(draft);
    if (!mounted) return;
    if (ok) {
      ref.invalidate(weeklyLogsProvider(currentWeekStart));
      ref.invalidate(activityLogsProvider(localDateKey(today)));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã ghi ${draft.type.label} (${draft.durationMinutes} phút).',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF08090D) : const Color(0xFFF4F6FA);
    final cardBg = isDark ? const Color(0xFF151822) : Colors.white;
    final borderCol = isDark
        ? const Color(0xFF262B3A)
        : const Color(0xFFE4E7F0);
    final titleInk = isDark ? Colors.white : const Color(0xFF111111);
    final mutedInk = isDark ? const Color(0xFF9A9AA0) : const Color(0xFF64748B);
    final pillFill = isDark ? const Color(0xFF1E2230) : const Color(0xFFEAEFF7);

    final today = localDateOnly(ref.watch(localClockProvider));
    final currentWeekStart = weekStart(today);
    final weeklyLogs = ref.watch(weeklyLogsProvider(currentWeekStart)).value;
    final weekActivities = weeklyLogs?.activities ?? const <ActivityLog>[];
    final managed = ref.watch(managedWorkoutsProvider);
    if (managed.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (managed.hasError) {
      return Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          backgroundColor: bgColor,
          title: const Text('Tập luyện'),
        ),
        body: Center(
          child: TextButton(
            onPressed: () {
              ref.invalidate(managedContentProvider('workout_programs'));
              ref.invalidate(managedContentProvider('workout_movements'));
            },
            child: const Text('Chưa tải được buổi tập. Thử lại'),
          ),
        ),
      );
    }

    final savedIds = ref.watch(savedWorkoutIdsProvider);
    final savedWorkoutCount = managed.requireValue
        .where((w) => savedIds.contains(w.id))
        .length;
    final profile = ref.watch(userProfileProvider).value;
    final roadmap = buildGoalWorkoutRoadmap(
      goal: profile?.healthGoal,
      workouts: managed.requireValue,
    );

    final q = _search.text.trim().toLowerCase();
    final workouts = managed.requireValue.where((w) {
      if (_savedOnly && !savedIds.contains(w.id)) return false;
      if (_filter != null && w.tag != _filter) return false;
      if (q.isEmpty) return true;
      return w.name.toLowerCase().contains(q) ||
          w.subtitle.toLowerCase().contains(q) ||
          w.tag.toLowerCase().contains(q) ||
          w.equipment.toLowerCase().contains(q);
    }).toList();

    final bottomClearance = MediaQuery.paddingOf(context).bottom + 96;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: false,
        titleSpacing: 16,
        title: Text(
          'Tập luyện',
          style: theme.textTheme.titleLarge?.copyWith(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: titleInk,
            letterSpacing: -0.6,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Center(
              child: FilledButton.icon(
                key: const ValueKey('workouts-quick-log-btn'),
                onPressed: () => _openQuickLog(
                  today: today,
                  currentWeekStart: currentWeekStart,
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: isDark
                      ? const Color(0xFF22C55E)
                      : const Color(0xFF16A34A),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(AppIcons.plus, size: 15),
                label: const Text(
                  'Ghi tập',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              ),
            ),
          ),
          // Favorite workouts toggle button beside the (i) info button
          Badge(
            isLabelVisible: savedWorkoutCount > 0,
            label: Text('$savedWorkoutCount'),
            backgroundColor: titleInk,
            textColor: bgColor,
            offset: const Offset(-4, 4),
            child: IconButton(
              key: const ValueKey('toggle-saved-workouts'),
              tooltip: _savedOnly ? 'Hiện tất cả buổi tập' : 'Bài tập yêu thích',
              onPressed: () => setState(() => _savedOnly = !_savedOnly),
              icon: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _savedOnly ? titleInk : pillFill,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _savedOnly ? AppIcons.bookmarkFill : AppIcons.bookmarkMinus,
                  color: _savedOnly ? bgColor : titleInk,
                  size: 17,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Nguồn GIF và tập luyện an toàn',
            onPressed: () => showExerciseMediaInfo(context),
            icon: Icon(AppIcons.info, color: mutedInk, size: 20),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 4, 16, bottomClearance),
            children: [
              WorkoutSectionTabs(
                sessionsSelected: true,
                onLibrary: widget.onLibrary,
                onSessions: () {},
              ),
              if (!_savedOnly) ...[
                const SizedBox(height: 16),
                // 1. Weekly Workout Overview card
                _WeeklyWorkoutSummaryCard(
                  today: today,
                  weekStartDay: currentWeekStart,
                  activities: weekActivities,
                  targetSessions: roadmap.sessionsPerWeek,
                  cardBg: cardBg,
                  subBg: pillFill,
                  borderCol: borderCol,
                ),
                const SizedBox(height: 20),
                // 2. Quick Sport Log horizontal strip
                Text(
                  'Ghi nhanh môn thể thao',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: titleInk,
                  ),
                ),
                const SizedBox(height: 10),
                _QuickSportLogRow(
                  cardBg: cardBg,
                  borderCol: borderCol,
                  isDark: isDark,
                  onSelect: (type, note) => _openQuickLog(
                    today: today,
                    currentWeekStart: currentWeekStart,
                    initialType: type,
                    initialNote: note,
                  ),
                ),
                const SizedBox(height: 20),
                // 3. Goal-personalized weekly workout roadmap
                GoalWorkoutRoadmapCard(workouts: managed.requireValue),
              ],
              const SizedBox(height: 22),
              Text(
                _savedOnly ? 'Buổi tập đã lưu' : 'Buổi tập có hướng dẫn',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: titleInk,
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final filter in <String?>[
                      null,
                      ...managed.requireValue.map((w) => w.tag).toSet(),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(filter ?? 'Tất cả'),
                          selected: _filter == filter,
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                          ),
                          backgroundColor: cardBg,
                          selectedColor: titleInk,
                          side: BorderSide(
                            color: _filter == filter ? titleInk : borderCol,
                          ),
                          shape: const StadiumBorder(),
                          labelStyle: TextStyle(
                            color: _filter == filter ? bgColor : titleInk,
                            fontWeight: _filter == filter
                                ? FontWeight.w700
                                : FontWeight.w500,
                            fontSize: 13,
                          ),
                          onSelected: (_) => setState(() => _filter = filter),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (workouts.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Column(
                    children: [
                      Icon(
                        _savedOnly ? AppIcons.bookmarkMinus : AppIcons.workout,
                        size: 34,
                        color: mutedInk,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _savedOnly
                            ? 'Chưa có buổi tập yêu thích nào'
                            : 'Không tìm thấy buổi tập phù hợp',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: mutedInk,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => setState(() {
                          _savedOnly = false;
                          _filter = null;
                          _search.clear();
                        }),
                        child: Text(
                          'Xem tất cả',
                          style: TextStyle(
                            color: titleInk,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                for (var i = 0; i < workouts.length; i++) ...[
                  _NtcPosterCard(
                    workout: workouts[i],
                    featured: i == 0 && _filter == null && !_savedOnly,
                    recommended: roadmap.isRecommended(workouts[i]),
                    accentPaletteIndex: i,
                  ),
                  const SizedBox(height: 14),
                ],
              if (!_savedOnly && weekActivities.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Hoạt động đã ghi tuần này',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: titleInk,
                  ),
                ),
                const SizedBox(height: 10),
                _WeeklyActivityHistoryCard(
                  activities: weekActivities,
                  cardBg: cardBg,
                  borderCol: borderCol,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NtcPosterCard extends ConsumerWidget {
  const _NtcPosterCard({
    required this.workout,
    required this.featured,
    required this.accentPaletteIndex,
    this.recommended = false,
  });

  final GuidedWorkout workout;
  final bool featured;
  final bool recommended;
  final int accentPaletteIndex;

  static const _palettes = <List<Color>>[
    [Color(0xFF1F2229), Color(0xFF0D0E12)],
    [Color(0xFF23212A), Color(0xFF0F0E14)],
    [Color(0xFF1B2227), Color(0xFF0C1013)],
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final saved = ref.watch(savedWorkoutIdsProvider).contains(workout.id);
    final durationLabel =
        '${workoutTime(WorkoutPace.standard.totalDuration(workout))} phút';
    final colors = _palettes[accentPaletteIndex % _palettes.length];

    final movement = workout.movements
        .where((item) => workoutExerciseIds.containsKey(item.id))
        .firstOrNull;
    final exercise = movement == null
        ? null
        : ref.watch(workoutExerciseProvider(movement.id));

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Material(
        color: colors.last,
        child: InkWell(
          key: ValueKey('workout-${workout.id}'),
          onTap: () => context.push('${AppRoutes.workouts}/${workout.id}'),
          child: SizedBox(
            // Unified card height and typography across all workout cards
            height: 206,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 1. Dark studio gradient backdrop
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: colors,
                    ),
                  ),
                ),
                // 2. Virtual-human exercise GIF character on the LEFT side,
                // background-stripped & gently dimmed into the dark surface
                if (exercise != null)
                  Positioned(
                    left: -6,
                    top: 10,
                    bottom: 0,
                    width: 176,
                    child: IgnorePointer(
                      child: ExerciseGifPreview(
                        entry: exercise,
                        autoLoad: true,
                        posterBackdrop: true,
                      ),
                    ),
                  ),
                // Subtle athletic watermark on far right
                Positioned(
                  right: -20,
                  top: 18,
                  child: Icon(
                    AppIcons.workout,
                    size: 132,
                    color: Colors.white.withValues(alpha: 0.045),
                  ),
                ),
                // 3. Smooth horizontal + vertical gradient scrim so the character
                // melts naturally into the dark card while face/silhouette stay crisp
                // and all typography remains high-contrast and effortless to read
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      stops: const [0.0, 0.42, 0.78, 1.0],
                      colors: [
                        colors.last.withValues(alpha: 0.18),
                        colors.last.withValues(alpha: 0.34),
                        colors.last.withValues(alpha: 0.72),
                        colors.last.withValues(alpha: 0.88),
                      ],
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.48, 1.0],
                      colors: [
                        Colors.black.withValues(alpha: 0.18),
                        Colors.black.withValues(alpha: 0.28),
                        Colors.black.withValues(alpha: 0.82),
                      ],
                    ),
                  ),
                ),
                // 4. Unified foreground typography & controls
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                recommended
                                    ? 'PHÙ HỢP MỤC TIÊU · ${workout.tag.toUpperCase()}'
                                    : featured
                                    ? 'NỔI BẬT · ${workout.tag.toUpperCase()}'
                                    : workout.tag.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            borderRadius: BorderRadius.circular(99),
                            onTap: () => ref
                                .read(savedWorkoutIdsProvider.notifier)
                                .toggle(workout.id),
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: saved
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                saved
                                    ? AppIcons.bookmarkFill
                                    : AppIcons.bookmarkMinus,
                                size: 17,
                                color: saved
                                    ? const Color(0xFF111111)
                                    : Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        workout.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 24,
                          letterSpacing: -0.5,
                          height: 1.12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '$durationLabel · ${workout.movements.length} động tác',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.82),
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF111111),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 0,
                              ),
                              minimumSize: const Size(0, 36),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: const StadiumBorder(),
                            ),
                            onPressed: () => context.push(
                              '${AppRoutes.workouts}/${workout.id}/session?pace=standard',
                            ),
                            child: const Text(
                              'Bắt đầu',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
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

class WorkoutDetailScreen extends StatefulWidget {
  const WorkoutDetailScreen({required this.workout, super.key});
  final GuidedWorkout workout;
  @override
  State<WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<WorkoutDetailScreen> {
  WorkoutPace _pace = WorkoutPace.standard;
  @override
  Widget build(BuildContext context) {
    final workout = widget.workout;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0A0A0C) : Colors.white;
    final titleInk = isDark ? Colors.white : const Color(0xFF111111);
    final mutedInk = isDark ? const Color(0xFF9A9AA0) : const Color(0xFF707072);
    final pillFill = isDark ? const Color(0xFF1A1A1F) : const Color(0xFFF4F4F5);
    final hairline = isDark ? const Color(0xFF1F1F24) : const Color(0xFFEAEAEA);

    final previewMovement =
        workout.movements
            .where((movement) => workoutExerciseIds.containsKey(movement.id))
            .firstOrNull ??
        workout.movements.first;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          workout.tag.toUpperCase(),
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: mutedInk,
          ),
        ),
        centerTitle: true,
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
          decoration: BoxDecoration(
            color: bgColor,
            border: Border(top: BorderSide(color: hairline)),
          ),
          child: Align(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  key: const ValueKey('start-workout'),
                  style: FilledButton.styleFrom(
                    backgroundColor: titleInk,
                    foregroundColor: bgColor,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => context.push(
                    '${AppRoutes.workouts}/${workout.id}/session?pace=${_pace.name}',
                  ),
                  child: Text(
                    'Bắt đầu buổi tập · ${workoutTime(_pace.totalDuration(workout))}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              // Virtual-human GIF stage (no YouTube modal)
              MovementMediaPreview(movement: previewMovement, height: 200),
              const SizedBox(height: 16),
              Text(
                workout.name,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: titleInk,
                  letterSpacing: -0.6,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                workout.subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: mutedInk,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              // NTC hairline spec strip
              Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  border: Border.symmetric(
                    horizontal: BorderSide(color: hairline),
                  ),
                ),
                child: Row(
                  children: [
                    _DetailStat(
                      value: workoutTime(_pace.totalDuration(workout)),
                      label: 'Phút',
                      titleInk: titleInk,
                      mutedInk: mutedInk,
                    ),
                    Container(width: 1, height: 30, color: hairline),
                    _DetailStat(
                      value: '${workout.movements.length}',
                      label: 'Động tác',
                      titleInk: titleInk,
                      mutedInk: mutedInk,
                    ),
                    Container(width: 1, height: 30, color: hairline),
                    _DetailStat(
                      value: '${_pace.roundsFor(workout)} vòng',
                      label: workout.equipment,
                      titleInk: titleInk,
                      mutedInk: mutedInk,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Text(
                    'Nhịp tập',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: titleInk,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${_pace.workFor(workout)}s tập · ${_pace.restFor(workout)}s nghỉ',
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: mutedInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final pace in WorkoutPace.values)
                    ChoiceChip(
                      key: ValueKey('workout-pace-${pace.name}'),
                      label: Text(pace.labelFor(workout)),
                      selected: _pace == pace,
                      showCheckmark: false,
                      backgroundColor: pillFill,
                      selectedColor: titleInk,
                      side: BorderSide.none,
                      labelStyle: TextStyle(
                        color: _pace == pace ? bgColor : titleInk,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      shape: const StadiumBorder(),
                      onSelected: (_) => setState(() => _pace = pace),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'ĐỘNG TÁC (${workout.movements.length})',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: mutedInk,
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < workout.movements.length; i++)
                MovementInstructionTile(
                  movement: workout.movements[i],
                  number: i + 1,
                  seconds: _pace.workFor(workout),
                  isLast: i == workout.movements.length - 1,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailStat extends StatelessWidget {
  const _DetailStat({
    required this.value,
    required this.label,
    required this.titleInk,
    required this.mutedInk,
  });

  final String value;
  final String label;
  final Color titleInk;
  final Color mutedInk;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: titleInk,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(color: mutedInk),
            ),
          ],
        ),
      ),
    );
  }
}

class MovementInstructionTile extends StatefulWidget {
  const MovementInstructionTile({
    required this.movement,
    required this.number,
    required this.seconds,
    this.isLast = false,
    super.key,
  });
  final WorkoutMovement movement;
  final int number, seconds;
  final bool isLast;
  @override
  State<MovementInstructionTile> createState() =>
      _MovementInstructionTileState();
}

class _MovementInstructionTileState extends State<MovementInstructionTile> {
  bool _open = false;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final titleInk = isDark ? Colors.white : const Color(0xFF111111);
    final mutedInk = isDark ? const Color(0xFF9A9AA0) : const Color(0xFF707072);
    final hairline = isDark ? const Color(0xFF1F1F24) : const Color(0xFFEAEAEA);

    return DecoratedBox(
      decoration: BoxDecoration(
        border: widget.isLast
            ? null
            : Border(bottom: BorderSide(color: hairline)),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(vertical: 4),
        shape: const Border(),
        collapsedShape: const Border(),
        key: ValueKey('movement-${widget.number}'),
        leading: SizedBox(
          width: 30,
          child: Text(
            '${widget.number}'.padLeft(2, '0'),
            style: TextStyle(
              color: mutedInk,
              fontWeight: FontWeight.w800,
              fontSize: 13,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        title: Text(
          widget.movement.name,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: titleInk,
          ),
        ),
        subtitle: Text(
          '${widget.seconds}s · ${widget.movement.focus}',
          style: TextStyle(fontSize: 12.5, color: mutedInk),
        ),
        onExpansionChanged: (value) => setState(() => _open = value),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_open)
                  Center(
                    child: MovementMediaPreview(
                      movement: widget.movement,
                      height: 165,
                    ),
                  ),
                for (var i = 0; i < widget.movement.steps.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      '${i + 1}. ${widget.movement.steps[i]}',
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                    ),
                  ),
                Text(
                  'Nhẹ hơn: ${widget.movement.easier}',
                  style: theme.textTheme.bodySmall?.copyWith(color: mutedInk),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

double _estimateActivityKcal(ActivityLog a) {
  if (a.caloriesBurned != null && a.caloriesBurned! > 0) {
    return a.caloriesBurned!;
  }
  final e = a.energyEstimate;
  if (e != null) {
    final met = activityMetForCode(e.metCode)?.met;
    if (met != null) {
      return met * e.weightKg * (e.durationSeconds / 3600.0);
    }
  }
  return a.durationMinutes * 5.0;
}

class _WeeklyWorkoutSummaryCard extends StatelessWidget {
  const _WeeklyWorkoutSummaryCard({
    required this.today,
    required this.weekStartDay,
    required this.activities,
    required this.targetSessions,
    required this.cardBg,
    required this.subBg,
    required this.borderCol,
  });

  final DateTime today;
  final DateTime weekStartDay;
  final List<ActivityLog> activities;
  final int targetSessions;
  final Color cardBg;
  final Color subBg;
  final Color borderCol;

  static const _dayLabels = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final green = const Color(0xFF22C55E);
    final numFmt = NumberFormat('#,##0', 'vi');

    final activeDayIndices = <int>{};
    var totalMinutes = 0;
    var totalKcal = 0.0;
    for (final a in activities) {
      totalMinutes += a.durationMinutes;
      totalKcal += _estimateActivityKcal(a);
      final idx = a.performedAt.toLocal().weekday - 1;
      if (idx >= 0 && idx < 7) activeDayIndices.add(idx);
    }
    final completedDays = activeDayIndices.length;
    final todayIdx = today.weekday - 1;

    return Container(
      key: const ValueKey('workouts-weekly-summary'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: green.withValues(alpha: isDark ? 0.2 : 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(AppIcons.flameFill, color: green, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tổng quan tuần này',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${DateFormat('dd/MM').format(weekStartDay)} – ${DateFormat('dd/MM').format(weekStartDay.add(const Duration(days: 6)))}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: green.withValues(alpha: isDark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$completedDays / $targetSessions ngày',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: green,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _SummaryMetricCol(
                value: '${activities.length}',
                label: 'Buổi tập',
              ),
              _SummaryMetricCol(
                value: numFmt.format(totalMinutes),
                label: 'Phút vận động',
              ),
              _SummaryMetricCol(
                value: numFmt.format(totalKcal.round()),
                label: 'Kcal ước tính',
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: borderCol),
          const SizedBox(height: 14),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        _dayLabels[i],
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: i == todayIdx
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: i == todayIdx
                              ? theme.colorScheme.onSurface
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: activeDayIndices.contains(i) ? green : subBg,
                          border: i == todayIdx && !activeDayIndices.contains(i)
                              ? Border.all(
                                  color: theme.colorScheme.onSurface,
                                  width: 1.5,
                                )
                              : null,
                        ),
                        child: activeDayIndices.contains(i)
                            ? const Icon(
                                AppIcons.checkBold,
                                size: 15,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryMetricCol extends StatelessWidget {
  const _SummaryMetricCol({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickSportLogRow extends StatelessWidget {
  const _QuickSportLogRow({
    required this.cardBg,
    required this.borderCol,
    required this.isDark,
    required this.onSelect,
  });

  final Color cardBg;
  final Color borderCol;
  final bool isDark;
  final void Function(ActivityType type, String? note) onSelect;

  static const _sports = [
    (
      label: 'Chạy bộ',
      type: ActivityType.running,
      note: null,
      icon: AppIcons.flameFill,
      color: Color(0xFFEF4444),
    ),
    (
      label: 'Gym / Tạ',
      type: ActivityType.strength,
      note: null,
      icon: AppIcons.barbellFill,
      color: Color(0xFF3B82F6),
    ),
    (
      label: 'Đạp xe',
      type: ActivityType.cycling,
      note: null,
      icon: AppIcons.activity,
      color: Color(0xFF10B981),
    ),
    (
      label: 'Đi bộ',
      type: ActivityType.walking,
      note: null,
      icon: AppIcons.walkFill,
      color: Color(0xFF14B8A6),
    ),
    (
      label: 'Bơi lội',
      type: ActivityType.other,
      note: 'Bơi lội',
      icon: AppIcons.dropFill,
      color: Color(0xFF0EA5E9),
    ),
    (
      label: 'Yoga',
      type: ActivityType.yoga,
      note: null,
      icon: AppIcons.sparkles,
      color: Color(0xFF8B5CF6),
    ),
    (
      label: 'Khác',
      type: ActivityType.other,
      note: null,
      icon: AppIcons.plus,
      color: Color(0xFF64748B),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 88,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _sports.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final s = _sports[index];
          return Material(
            color: cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: borderCol),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onSelect(s.type, s.note),
              child: SizedBox(
                width: 86,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: s.color.withValues(alpha: isDark ? 0.22 : 0.13),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(s.icon, size: 18, color: s.color),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        s.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WeeklyActivityHistoryCard extends StatelessWidget {
  const _WeeklyActivityHistoryCard({
    required this.activities,
    required this.cardBg,
    required this.borderCol,
  });

  final List<ActivityLog> activities;
  final Color cardBg;
  final Color borderCol;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sorted = [...activities]
      ..sort((a, b) => b.performedAt.compareTo(a.performedAt));
    final dateFmt = DateFormat('dd/MM · HH:mm');
    final numFmt = NumberFormat('#,##0', 'vi');

    return Material(
      color: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: borderCol),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < sorted.length; i++) ...[
            if (i > 0) Divider(height: 1, color: borderCol),
            ListTile(
              dense: true,
              leading: CircleAvatar(
                radius: 17,
                backgroundColor: const Color(
                  0xFF22C55E,
                ).withValues(alpha: 0.14),
                child: const Icon(
                  AppIcons.workout,
                  size: 16,
                  color: Color(0xFF22C55E),
                ),
              ),
              title: Text(
                sorted[i].note.trim().isNotEmpty
                    ? '${sorted[i].type.label} · ${sorted[i].note.trim()}'
                    : sorted[i].type.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                dateFmt.format(sorted[i].performedAt.toLocal()),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              trailing: Text(
                '${sorted[i].durationMinutes}p · ${numFmt.format(_estimateActivityKcal(sorted[i]).round())} kcal',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF22C55E),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
