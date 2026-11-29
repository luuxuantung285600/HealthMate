import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/profile_avatar.dart';
import '../../profile/providers/profile_providers.dart';
import '../models/exercise_library_entry.dart';
import '../models/goal_workout_plan.dart';
import '../providers/exercise_library_providers.dart';
import '../providers/managed_workout_providers.dart';
import 'exercise_gif_preview.dart';
import 'workout_ui.dart';

String _levelLabelForEquipment(String equipment) => switch (equipment) {
  'bodyweight' => 'Cơ bản',
  'band' => 'Cơ bản',
  'barbell' || 'kettlebell' => 'Nâng cao',
  _ => 'Trung bình',
};

class ExerciseLibraryScreen extends ConsumerStatefulWidget {
  const ExerciseLibraryScreen({this.onOpenWorkouts, super.key});
  final VoidCallback? onOpenWorkouts;

  @override
  ConsumerState<ExerciseLibraryScreen> createState() =>
      _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends ConsumerState<ExerciseLibraryScreen> {
  final _search = TextEditingController();
  String? _region, _equipment;
  bool _savedOnly = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clear() => setState(() {
    _search.clear();
    _region = null;
    _equipment = null;
    _savedOnly = false;
  });

  Future<void> _showFilters() async {
    var region = _region, equipment = _equipment;
    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .82,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 16, 12),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      Text(
                        'Lọc động tác',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextButton(
                        onPressed: () => update(() {
                          region = null;
                          equipment = null;
                        }),
                        child: const Text('Đặt lại'),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Vùng cơ thể',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final item in {
                              '': 'Tất cả',
                              ...exerciseRegions,
                            }.entries)
                              ChoiceChip(
                                label: Text(item.value),
                                selected: (region ?? '') == item.key,
                                onSelected: (_) => update(
                                  () => region = item.key.isEmpty
                                      ? null
                                      : item.key,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Dụng cụ',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final item in {
                              '': 'Tất cả dụng cụ',
                              ...exerciseEquipments,
                            }.entries)
                              ChoiceChip(
                                key: ValueKey('equipment-${item.key}'),
                                label: Text(item.value),
                                selected: (equipment ?? '') == item.key,
                                onSelected: (_) => update(
                                  () => equipment = item.key.isEmpty
                                      ? null
                                      : item.key,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: FilledButton(
                    key: const ValueKey('apply-exercise-filters'),
                    style: workoutButtonStyle(context),
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Áp dụng bộ lọc'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (applied == true && mounted) {
      setState(() {
        _region = region;
        _equipment = equipment;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0D0F14) : Colors.white;
    final titleInk = isDark ? const Color(0xFFF5F5F7) : const Color(0xFF111111);
    final mutedInk = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF75757A);
    final pillFill = isDark ? const Color(0xFF1A1D26) : const Color(0xFFF4F4F6);
    final hairline = isDark ? const Color(0xFF1F222C) : const Color(0xFFEBEBEF);

    final canPop = Navigator.canPop(context);
    final showMenuLeading = !canPop || widget.onOpenWorkouts != null;

    final filterButton = Badge(
      isLabelVisible: _equipment != null,
      backgroundColor: titleInk,
      child: IconButton(
        key: const ValueKey('exercise-filters'),
        tooltip: 'Lọc động tác',
        onPressed: _showFilters,
        icon: Icon(
          showMenuLeading ? AppIcons.menu : AppIcons.slidersHorizontal,
          color: titleInk,
          size: 23,
        ),
      ),
    );

    final library = ref.watch(exerciseLibraryProvider);
    final savedIds = ref.watch(savedWorkoutIdsProvider);
    final savedExerciseCount =
        library.value?.where((e) => savedIds.contains(e.id)).length ?? 0;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: showMenuLeading
          ? null
          : AppBar(
              backgroundColor: bgColor,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              centerTitle: false,
              title: Text(
                'Thư viện động tác',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: titleInk,
                  letterSpacing: -0.3,
                ),
              ),
              actions: [
                filterButton,
                Badge(
                  isLabelVisible: savedExerciseCount > 0,
                  label: Text('$savedExerciseCount'),
                  backgroundColor: titleInk,
                  textColor: bgColor,
                  offset: const Offset(-4, 4),
                  child: IconButton(
                    key: const ValueKey('toggle-saved-exercises'),
                    tooltip: _savedOnly
                        ? 'Hiện tất cả động tác'
                        : 'Động tác yêu thích',
                    onPressed: () => setState(() => _savedOnly = !_savedOnly),
                    icon: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: _savedOnly ? titleInk : pillFill,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _savedOnly
                            ? AppIcons.bookmarkFill
                            : AppIcons.bookmarkMinus,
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
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: ColoredBox(
                  color: hairline,
                  child: const SizedBox(height: 1, width: double.infinity),
                ),
              ),
            ),
      body: SafeArea(
        top: showMenuLeading,
        bottom: false,
        child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: library.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(AppIcons.cloudAlert, size: 40),
                    const SizedBox(height: 16),
                    const Text(
                      'Chưa tải được thư viện động tác. Kiểm tra kết nối và thử lại.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => ref.invalidate(exerciseLibraryProvider),
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            ),
            data: (entries) {
              final baseFiltered = filterExerciseLibrary(
                entries,
                query: _search.text,
                region: _region,
                equipment: _equipment,
              );
              final filtered = _savedOnly
                  ? baseFiltered
                        .where((e) => savedIds.contains(e.id))
                        .toList(growable: false)
                  : baseFiltered;
              final hasFilters =
                  _search.text.isNotEmpty ||
                  _region != null ||
                  _equipment != null ||
                  _savedOnly;
              final bottomClearance = MediaQuery.paddingOf(context).bottom + 32;

              final sectionTitle = _savedOnly
                  ? 'Động tác yêu thích'
                  : _region != null
                  ? (exerciseRegions[_region!] ?? 'Chế độ kết hợp')
                  : 'Chế độ kết hợp';

              return CustomScrollView(
                key: const ValueKey('exercise-library-scroll'),
                scrollCacheExtent: const ScrollCacheExtent.pixels(0),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      MediaQuery.textScalerOf(context).scale(1) > 1.5 ? 8 : 18,
                      20,
                      0,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Soft borderless stadium search bar (Nike Training Club style)
                          TextField(
                            key: const ValueKey('exercise-search'),
                            controller: _search,
                            textInputAction: TextInputAction.search,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: titleInk,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Tìm kiếm',
                              labelText: 'Tìm động tác',
                              floatingLabelBehavior:
                                  FloatingLabelBehavior.never,
                              hintStyle: theme.textTheme.bodyMedium?.copyWith(
                                color: mutedInk,
                                fontWeight: FontWeight.w400,
                              ),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical:
                                    MediaQuery.textScalerOf(context).scale(1) >
                                        1.5
                                    ? 6
                                    : 13,
                              ),
                              prefixIcon: Padding(
                                padding: const EdgeInsets.only(
                                  left: 16,
                                  right: 10,
                                ),
                                child: Icon(
                                  AppIcons.search,
                                  size: 19,
                                  color: mutedInk,
                                ),
                              ),
                              prefixIconConstraints: const BoxConstraints(
                                minWidth: 42,
                                minHeight: 20,
                              ),
                              suffixIcon: _search.text.isEmpty
                                  ? null
                                  : IconButton(
                                      key: const ValueKey(
                                        'clear-exercise-search',
                                      ),
                                      tooltip: 'Xóa từ khóa',
                                      onPressed: () => setState(_search.clear),
                                      icon: Icon(
                                        AppIcons.x,
                                        size: 17,
                                        color: mutedInk,
                                      ),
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
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(999),
                                borderSide: BorderSide(
                                  color: titleInk.withValues(alpha: 0.25),
                                ),
                              ),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          if (widget.onOpenWorkouts != null) ...[
                            SizedBox(
                              height:
                                  MediaQuery.textScalerOf(context).scale(1) >
                                      1.5
                                  ? 6
                                  : 14,
                            ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: WorkoutSectionTabs(
                                    sessionsSelected: false,
                                    onLibrary: () {},
                                    onSessions: widget.onOpenWorkouts!,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const ProfileAvatar(size: 40),
                              ],
                            ),
                            if (_search.text.isEmpty &&
                                MediaQuery.textScalerOf(context).scale(1) <=
                                    1.5) ...[
                              const SizedBox(height: 12),
                              Builder(
                                builder: (ctx) {
                                  final profile = ref
                                      .watch(userProfileProvider)
                                      .value;
                                  final workouts =
                                      ref.watch(managedWorkoutsProvider).value ??
                                      const [];
                                  final roadmap = buildGoalWorkoutRoadmap(
                                    goal: profile?.healthGoal,
                                    workouts: workouts,
                                  );
                                  return InkWell(
                                    key: const ValueKey(
                                      'open-goal-workout-roadmap',
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: widget.onOpenWorkouts,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 11,
                                      ),
                                      decoration: BoxDecoration(
                                        color: pillFill,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            AppIcons.sparkles,
                                            size: 18,
                                            color: titleInk,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  roadmap.title,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: theme
                                                      .textTheme
                                                      .titleSmall
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: titleInk,
                                                      ),
                                                ),
                                                Text(
                                                  '${roadmap.sessionsPerWeek} buổi/tuần · Xem lịch tập theo mục tiêu',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: theme
                                                      .textTheme
                                                      .bodySmall
                                                      ?.copyWith(
                                                        color: mutedInk,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Icon(
                                            AppIcons.chevronRight,
                                            size: 18,
                                            color: mutedInk,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                          SizedBox(
                            height:
                                MediaQuery.textScalerOf(context).scale(1) > 1.5
                                ? 6
                                : 14,
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          for (final item in {
                            '': 'Tất cả',
                            ...exerciseRegions,
                          }.entries)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                key: ValueKey('region-${item.key}'),
                                label: Text(item.value),
                                selected: (_region ?? '') == item.key,
                                showCheckmark: false,
                                backgroundColor: pillFill,
                                selectedColor: titleInk,
                                side: BorderSide.none,
                                shape: const StadiumBorder(),
                                labelStyle: TextStyle(
                                  color: (_region ?? '') == item.key
                                      ? bgColor
                                      : mutedInk,
                                  fontWeight: (_region ?? '') == item.key
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  fontSize: 13,
                                ),
                                onSelected: (_) => setState(
                                  () => _region = item.key.isEmpty
                                      ? null
                                      : item.key,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 12 : 22,
                      20,
                      MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 8 : 14,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sectionTitle,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: titleInk,
                              letterSpacing: -0.4,
                            ),
                          ),
                          if (MediaQuery.textScalerOf(context).scale(1) <=
                              1.5) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Sẵn sàng cho mọi mục tiêu vận động. Rèn luyện sức mạnh, khả năng kiểm soát cơ và sức bền cùng lúc.',
                              maxLines:
                                  MediaQuery.textScalerOf(context).scale(1) >
                                      1.3
                                  ? 2
                                  : 4,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontSize: 15,
                                height: 1.45,
                                color: mutedInk,
                              ),
                            ),
                          ],
                          SizedBox(
                            height:
                                MediaQuery.textScalerOf(context).scale(1) > 1.5
                                ? 4
                                : 10,
                          ),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 6,
                            children: [
                              Text(
                                '${filtered.length} động tác',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: mutedInk,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (hasFilters)
                                TextButton(
                                  key: const ValueKey('clear-exercise-filters'),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: _clear,
                                  child: const Text('Xóa bộ lọc'),
                                ),
                            ],
                          ),
                          if (_equipment != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: WorkoutTag(
                                exerciseEquipments[_equipment]!,
                                icon: AppIcons.dumbbell,
                              ),
                            ),
                          if (entries.isEmpty || filtered.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 36),
                              child: Center(
                                child: Column(
                                  children: [
                                    Icon(
                                      entries.isEmpty
                                          ? AppIcons.dumbbell
                                          : AppIcons.searchX,
                                      size: 36,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      entries.isEmpty
                                          ? 'Thư viện chưa có động tác đang hiển thị. Vui lòng quay lại sau.'
                                          : 'Không tìm thấy động tác phù hợp. Hãy đổi từ khóa hoặc bộ lọc.',
                                      textAlign: TextAlign.center,
                                    ),
                                    if (hasFilters)
                                      TextButton(
                                        onPressed: _clear,
                                        child: const Text(
                                          'Xem tất cả động tác',
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverList.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: _ExerciseCard(
                          key: ValueKey(
                            'exercise-card-${filtered[index].id}-${filtered[index].sourceId}',
                          ),
                          entry: filtered[index],
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(20, 4, 20, bottomClearance),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (filtered.isNotEmpty) ...[
                            InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: hasFilters
                                  ? _clear
                                  : widget.onOpenWorkouts,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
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
                            const SizedBox(height: 16),
                          ],
                          Text(
                            'Khởi động trước khi tập. Dừng nếu đau, chóng mặt hoặc khó chịu. Hướng dẫn không thay thế tư vấn y tế.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: mutedInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
      ),
    );
  }
}

class _ExerciseCard extends ConsumerWidget {
  const _ExerciseCard({required this.entry, super.key});
  final ExerciseLibraryEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final titleInk = isDark ? const Color(0xFFF5F5F7) : const Color(0xFF111111);
    final mutedInk = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF75757A);
    final saved = ref.watch(savedWorkoutIdsProvider).contains(entry.id);

    final equipmentLabel = exerciseEquipments[entry.equipment] ?? entry.equipment;
    final regionLabel = exerciseRegions[entry.region] ?? entry.region;
    final levelLabel = _levelLabelForEquipment(entry.equipment);

    final bookmarkButton = IconButton(
      tooltip: saved ? 'Bỏ lưu động tác' : 'Lưu động tác',
      onPressed: () =>
          ref.read(savedWorkoutIdsProvider.notifier).toggle(entry.id),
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
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('exercise-${entry.id}'),
        borderRadius: BorderRadius.circular(10),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ExerciseLibraryDetailScreen(exerciseId: entry.id),
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(1);
            final stacked = constraints.maxWidth < 260;
            final thumbSize = textScale > 1.4 ? 76.0 : 104.0;
            final media = ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ExerciseGifPreview(
                key: ValueKey('exercise-inline-${entry.id}-${entry.sourceId}'),
                entry: entry,
                autoLoad: true,
                compact: true,
                thumbnail: true,
                height: stacked ? 140 : thumbSize,
              ),
            );
            final details = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  entry.name,
                  maxLines: textScale > 1.5 ? 1 : (stacked ? 3 : 2),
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
                  '$levelLabel · $equipmentLabel · $regionLabel',
                  maxLines: textScale > 1.5 ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: 14,
                    color: mutedInk,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.steps.length} bước hướng dẫn',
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
                  media,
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
                SizedBox(width: thumbSize, height: thumbSize, child: media),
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

class ExerciseLibraryDetailScreen extends ConsumerWidget {
  const ExerciseLibraryDetailScreen({required this.exerciseId, super.key});
  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context), scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hướng dẫn động tác'),
        actions: [
          IconButton(
            tooltip: 'Nguồn GIF và tập luyện an toàn',
            onPressed: () => showExerciseMediaInfo(context),
            icon: const Icon(AppIcons.info),
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ref
              .watch(exerciseLibraryProvider)
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(
                  child: FilledButton(
                    onPressed: () => ref.invalidate(exerciseLibraryProvider),
                    child: const Text('Tải lại hướng dẫn'),
                  ),
                ),
                data: (entries) {
                  final entry = entries
                      .where((entry) => entry.id == exerciseId)
                      .firstOrNull;
                  if (entry == null) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Động tác này hiện không còn trong thư viện. Quay lại để chọn động tác khác.',
                        ),
                      ),
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                    children: [
                      WorkoutHeading(
                        eyebrow: exerciseRegions[entry.region] ?? entry.region,
                        title: entry.name,
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          WorkoutTag(
                            exerciseEquipments[entry.equipment] ??
                                entry.equipment,
                            icon: AppIcons.dumbbell,
                          ),
                          WorkoutTag(
                            'Nhóm cơ: ${entry.target}',
                            icon: AppIcons.activity,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      ExerciseGifPreview(
                        autoLoad: true,
                        stage: true,
                        height: 280,
                        key: ValueKey('${entry.id}-${entry.sourceId}'),
                        entry: entry,
                      ),
                      const SizedBox(height: 28),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Cách thực hiện',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            '${entry.steps.length} bước',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      for (
                        var index = 0;
                        index < entry.steps.length;
                        index++
                      ) ...[
                        WorkoutStep(
                          number: index + 1,
                          text: entry.steps[index],
                        ),
                        if (index < entry.steps.length - 1)
                          const Divider(height: 1),
                      ],
                      const SizedBox(height: 8),
                      Container(
                        decoration: workoutPanel(context),
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  AppIcons.lightbulb,
                                  color: workoutAccent(context),
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Cách tập nhẹ hơn',
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(entry.easier),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Khởi động trước khi tập, thực hiện chậm và trong tầm thoải mái. Dừng nếu đau, chóng mặt hoặc khó chịu. Thông tin chỉ hỗ trợ thói quen vận động, không thay thế tư vấn y tế.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  );
                },
              ),
        ),
      ),
    );
  }
}
