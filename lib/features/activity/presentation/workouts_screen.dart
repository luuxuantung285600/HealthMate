import '../../../core/config/managed_content.dart';
import '../../../core/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/utils/local_date_key.dart';
import '../../../shared/providers/local_clock_provider.dart';
import '../models/activity_log.dart';
import '../models/guided_workout.dart';
import '../providers/activity_providers.dart';
import '../providers/managed_workout_providers.dart';
import '../providers/workout_exercise_provider.dart';
import 'exercise_gif_preview.dart';
import 'movement_media_preview.dart';
import 'workout_tutorial_sheet.dart';
import 'exercise_library_screen.dart';
import 'workout_ui.dart';

class WorkoutsScreen extends StatefulWidget {
  const WorkoutsScreen({super.key});
  @override
  State<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends State<WorkoutsScreen> {
  bool _showSessions = false;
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

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0D0F14) : Colors.white;
    final titleInk = isDark ? const Color(0xFFF5F5F7) : const Color(0xFF111111);
    final mutedInk = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF75757A);
    final pillFill = isDark ? const Color(0xFF1A1D26) : const Color(0xFFF4F4F6);
    final hairline = isDark ? const Color(0xFF1F222C) : const Color(0xFFEBEBEF);

    final day = localDateKey(ref.watch(localClockProvider));
    final logs = ref.watch(activityLogsProvider(day));
    final managed = ref.watch(managedWorkoutsProvider);
    if (managed.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (managed.hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Buổi tập')),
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

    final q = _search.text.trim().toLowerCase();
    final workouts = managed.requireValue.where((w) {
      if (_filter != null && w.tag != _filter) return false;
      if (q.isEmpty) return true;
      return w.name.toLowerCase().contains(q) ||
          w.subtitle.toLowerCase().contains(q) ||
          w.tag.toLowerCase().contains(q) ||
          w.equipment.toLowerCase().contains(q);
    }).toList();

    final bottomClearance = MediaQuery.paddingOf(context).bottom + 32;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 6,
        leading: IconButton(
          tooltip: 'Thư viện động tác',
          onPressed: widget.onLibrary,
          icon: Icon(AppIcons.menu, color: titleInk, size: 23),
        ),
        title: Text(
          'Tập luyện',
          style: theme.textTheme.titleLarge?.copyWith(
            fontSize: 21,
            fontWeight: FontWeight.w700,
            color: titleInk,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Nguồn GIF và tập luyện an toàn',
            onPressed: () => showExerciseMediaInfo(context),
            icon: Icon(AppIcons.info, color: mutedInk, size: 20),
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: ColoredBox(
            color: hairline,
            child: const SizedBox(height: 1, width: double.infinity),
          ),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: EdgeInsets.fromLTRB(20, 18, 20, bottomClearance),
            children: [
              TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                style: theme.textTheme.bodyMedium?.copyWith(color: titleInk),
                decoration: InputDecoration(
                  hintText: 'Tìm kiếm',
                  hintStyle: theme.textTheme.bodyMedium?.copyWith(
                    color: mutedInk,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(left: 16, right: 10),
                    child: Icon(AppIcons.search, size: 19, color: mutedInk),
                  ),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 42,
                    minHeight: 20,
                  ),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Xóa từ khóa',
                          onPressed: () => setState(_search.clear),
                          icon: Icon(AppIcons.x, size: 17, color: mutedInk),
                        ),
                  filled: true,
                  fillColor: pillFill,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              WorkoutSectionTabs(
                sessionsSelected: true,
                onLibrary: widget.onLibrary,
                onSessions: () {},
              ),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final filter in <String?>[
                      null,
                      ...managed.requireValue.map((w) => w.tag).toSet(),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(filter ?? 'Tất cả'),
                          selected: _filter == filter,
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          backgroundColor: pillFill,
                          selectedColor: titleInk,
                          side: BorderSide.none,
                          shape: const StadiumBorder(),
                          labelStyle: TextStyle(
                            color: _filter == filter ? bgColor : mutedInk,
                            fontWeight: _filter == filter
                                ? FontWeight.w600
                                : FontWeight.w500,
                            fontSize: 13,
                          ),
                          onSelected: (_) => setState(() => _filter = filter),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text(
                _filter ?? 'Chế độ kết hợp',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: titleInk,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Sẵn sàng cho mọi thử thách. Bài tập kết hợp rèn luyện sức mạnh, điều hòa nhịp thở và sức bền cùng lúc. Bạn đã sẵn sàng khám phá giới hạn của mình?',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 15,
                  height: 1.45,
                  color: mutedInk,
                ),
              ),
              const SizedBox(height: 22),
              for (final workout in workouts) ...[
                _WorkoutCard(workout: workout),
                const SizedBox(height: 20),
              ],
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: (_filter != null || _search.text.isNotEmpty)
                    ? () => setState(() {
                        _filter = null;
                        _search.clear();
                      })
                    : widget.onLibrary,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    'Xem tất cả',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: mutedInk,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                decoration: BoxDecoration(
                  border: Border.symmetric(
                    horizontal: BorderSide(color: hairline),
                  ),
                ),
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  children: [
                    Icon(AppIcons.activity, color: mutedInk, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: logs.when(
                        data: (items) => Text(
                          items.isEmpty
                              ? 'Chưa có vận động đã ghi'
                              : '${totalActivityMinutes(items)} phút đã ghi nhận',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: mutedInk,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        loading: () => const Text('Đang tải vận động hôm nay…'),
                        error: (_, _) => Row(
                          children: [
                            const Expanded(
                              child: Text('Chưa tải được nhật ký hôm nay.'),
                            ),
                            TextButton(
                              onPressed: () =>
                                  ref.invalidate(activityLogsProvider(day)),
                              child: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Thời lượng gồm thời gian chuẩn bị và nghỉ ở nhịp tiêu chuẩn. Khởi động riêng trước khi bắt đầu; dừng nếu đau, chóng mặt hoặc khó chịu.',
                style: theme.textTheme.bodySmall?.copyWith(color: mutedInk),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkoutCard extends ConsumerWidget {
  const _WorkoutCard({required this.workout});
  final GuidedWorkout workout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final titleInk = isDark ? const Color(0xFFF5F5F7) : const Color(0xFF111111);
    final mutedInk = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF75757A);
    final saved = ref.watch(savedWorkoutIdsProvider).contains(workout.id);

    final movement = workout.movements
        .where((item) => workoutExerciseIds.containsKey(item.id))
        .firstOrNull;
    final exercise = movement == null
        ? null
        : ref.watch(workoutExerciseProvider(movement.id));

    Widget buildThumb(double height) => ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: exercise == null
          ? SizedBox(
              height: height,
              width: double.infinity,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF3A3D45), Color(0xFF17181C)],
                  ),
                ),
                child: Center(
                  child: Icon(
                    AppIcons.workout,
                    size: 28,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ),
            )
          : ExerciseGifPreview(
              entry: exercise,
              autoLoad: true,
              compact: true,
              thumbnail: true,
              height: height,
            ),
    );

    final durationLabel =
        '${workoutTime(WorkoutPace.standard.totalDuration(workout))} phút';

    final bookmarkButton = IconButton(
      tooltip: saved ? 'Bỏ lưu buổi tập' : 'Lưu buổi tập',
      onPressed: () =>
          ref.read(savedWorkoutIdsProvider.notifier).toggle(workout.id),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      icon: Icon(
        saved ? AppIcons.bookmarkFill : AppIcons.bookmarkMinus,
        size: 21,
        color: saved ? titleInk : mutedInk,
      ),
    );

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey('workout-${workout.id}'),
        borderRadius: BorderRadius.circular(10),
        onTap: () => context.push('${AppRoutes.workouts}/${workout.id}'),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stacked =
                MediaQuery.textScalerOf(context).scale(1) > 1.4 ||
                constraints.maxWidth < 310;
            final details = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  workout.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: titleInk,
                    height: 1.28,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tiêu chuẩn · ${workout.equipment} · ${workout.tag}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: 14,
                    color: mutedInk,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  durationLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: 14,
                    color: mutedInk,
                    height: 1.35,
                  ),
                ),
              ],
            );

            if (stacked) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  buildThumb(150),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: details),
                      bookmarkButton,
                    ],
                  ),
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 104, height: 104, child: buildThumb(104)),
                const SizedBox(width: 16),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: details,
                  ),
                ),
                const SizedBox(width: 8),
                bookmarkButton,
              ],
            );
          },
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
    final workout = widget.workout, theme = Theme.of(context);
    final previewMovement =
        workout.movements
            .where((movement) => workoutExerciseIds.containsKey(movement.id))
            .firstOrNull ??
        workout.movements.first;
    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết buổi tập')),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Align(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('start-workout'),
                  style: workoutButtonStyle(context),
                  onPressed: () => context.push(
                    '${AppRoutes.workouts}/${workout.id}/session?pace=${_pace.name}',
                  ),
                  icon: const Icon(AppIcons.play, size: 20),
                  label: Text(
                    'Bắt đầu · ${workoutTime(_pace.totalDuration(workout))}',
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
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              WorkoutHeading(
                eyebrow: workout.tag,
                title: workout.name,
                description: workout.subtitle,
              ),
              const SizedBox(height: 16),
              MovementMediaPreview(
                movement: previewMovement,
                height: 230,
                onTap: () => showWorkoutTutorial(context, previewMovement),
              ),
              Text(
                'Minh họa: ${previewMovement.name}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              WorkoutMetrics(
                items: [
                  (
                    value: workoutTime(_pace.totalDuration(workout)),
                    label: 'phút, gồm nghỉ',
                  ),
                  (value: '${workout.movements.length}', label: 'động tác'),
                  (value: '${_pace.roundsFor(workout)}', label: 'vòng tập'),
                ],
              ),
              const SizedBox(height: 28),
              Text(
                'Chọn nhịp tập',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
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
                      selectedColor: theme.colorScheme.onSurface,
                      labelStyle: TextStyle(
                        color: _pace == pace
                            ? theme.colorScheme.surface
                            : theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                      onSelected: (_) => setState(() => _pace = pace),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '${_pace.workFor(workout)} giây tập · ${_pace.restFor(workout)} giây nghỉ · 5 giây chuẩn bị. Không nghỉ sau lượt cuối.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: theme.colorScheme.onSurface,
                      width: 2,
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Chuẩn bị',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(workout.equipment),
                      const SizedBox(height: 8),
                      Text(
                        'Khởi động riêng trước khi bắt đầu. Tập trong tầm thoải mái; bộ đếm không xác nhận động tác hay đo calo tiêu hao.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),
              Text(
                'Động tác trong mỗi vòng',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              for (var i = 0; i < workout.movements.length; i++)
                MovementInstructionTile(
                  movement: workout.movements[i],
                  number: i + 1,
                  seconds: _pace.workFor(workout),
                ),
            ],
          ),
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
    super.key,
  });
  final WorkoutMovement movement;
  final int number, seconds;
  @override
  State<MovementInstructionTile> createState() =>
      _MovementInstructionTileState();
}

class _MovementInstructionTileState extends State<MovementInstructionTile> {
  bool _open = false;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(
        bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
    ),
    child: ExpansionTile(
      tilePadding: const EdgeInsets.symmetric(vertical: 6),
      shape: const Border(),
      collapsedShape: const Border(),
      key: ValueKey('movement-${widget.number}'),
      leading: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,

        child: Text(
          '${widget.number}'.padLeft(2, '0'),
          style: TextStyle(
            color: workoutAccent(context),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      title: Text(
        widget.movement.name,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text('${widget.seconds} giây · ${widget.movement.focus}'),
      onExpansionChanged: (value) => setState(() => _open = value),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_open)
                Center(
                  child: MovementMediaPreview(
                    movement: widget.movement,
                    onTap: () => showWorkoutTutorial(context, widget.movement),
                  ),
                ),
              for (var i = 0; i < widget.movement.steps.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('${i + 1}. ${widget.movement.steps[i]}'),
                ),
              Text(
                'Nhẹ hơn: ${widget.movement.easier}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
