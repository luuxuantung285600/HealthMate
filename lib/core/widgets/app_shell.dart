import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/journal/providers/journal_date_provider.dart';
import '../../features/journal/providers/journal_quick_action_provider.dart';
import '../router/app_routes.dart';
import '../theme/app_feature_visuals.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../theme/home_palette.dart';

Color _destinationColor(int branch, Brightness brightness) => switch (branch) {
  1 => AppFeatureVisual.nutrition.foreground(brightness),
  7 => AppFeatureVisual.workout.foreground(brightness),
  5 => AppFeatureVisual.report.foreground(brightness),
  _ =>
    brightness == Brightness.dark
        ? const Color(0xFFF5F7FA)
        : const Color(0xFF14161F),
};

class AppShell extends ConsumerWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  static const _visibleDestinations = [
    (
      branch: 0,
      label: 'Trang chủ',
      icon: AppIcons.home,
      selected: AppIcons.homeSelected,
      key: ValueKey('nav-dashboard'),
    ),
    (
      branch: 1,
      label: 'Nhật ký',
      icon: AppIcons.journal,
      selected: AppIcons.journalSelected,
      key: ValueKey('nav-journal'),
    ),
    (
      branch: 7,
      label: 'Tập luyện',
      icon: AppIcons.workout,
      selected: AppIcons.workoutSelected,
      key: ValueKey('nav-workouts'),
    ),
    (
      branch: 5,
      label: 'Tiến độ',
      icon: AppIcons.progress,
      selected: AppIcons.progressSelected,
      key: ValueKey('nav-progress'),
    ),
  ];

  void _selectBranch(int branch) {
    navigationShell.goBranch(
      branch,
      initialLocation: branch == navigationShell.currentIndex,
    );
  }

  void _runJournalAction(WidgetRef ref, JournalQuickAction action) {
    final day = navigationShell.currentIndex <= 1
        ? ref.read(journalDateProvider)
        : DateTime.now();
    ref.read(journalDateProvider.notifier).select(day);
    navigationShell.goBranch(1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(journalQuickActionProvider.notifier).request(action);
    });
  }

  void _openQuickAddSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      showDragHandle: false,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => _QuickAddSheet(
        onAddMeal: () {
          Navigator.of(sheetContext).pop();
          _runJournalAction(ref, JournalQuickAction.addMeal);
        },
        onScanBarcode: () {
          Navigator.of(sheetContext).pop();
          _runJournalAction(ref, JournalQuickAction.scanBarcode);
        },
        onScanPhoto: () {
          Navigator.of(sheetContext).pop();
          _runJournalAction(ref, JournalQuickAction.scanFood);
        },
        onAskAi: () {
          Navigator.of(sheetContext).pop();
          context.push(AppRoutes.chat);
        },
        onAddWater: () {
          Navigator.of(sheetContext).pop();
          _runJournalAction(ref, JournalQuickAction.addWater);
        },
        onRecipeSuggest: () {
          Navigator.of(sheetContext).pop();
          context.push(AppRoutes.chat);
        },
        onAddActivity: () {
          Navigator.of(sheetContext).pop();
          _runJournalAction(ref, JournalQuickAction.addActivity);
        },
        onWeight: () {
          Navigator.of(sheetContext).pop();
          context.push(AppRoutes.progress);
        },
        onCreateFood: () {
          Navigator.of(sheetContext).pop();
          context.push(AppRoutes.foodLibrary);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Theme(
      data: navigationShell.currentIndex == 0
          ? HomePalette.of(context)
          : Theme.of(context),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showRail = constraints.maxWidth >= AppSpacing.railBreakpoint;
          final currentBranch = navigationShell.currentIndex;
          final visibleIndex = _visibleDestinations.indexWhere(
            (destination) => destination.branch == currentBranch,
          );
          return Scaffold(
            extendBody: !showRail,
            body: SafeArea(
              bottom: showRail,
              child: Row(
                children: [
                  if (showRail) ...[
                    NavigationRail(
                      selectedIndex: visibleIndex < 0 ? null : visibleIndex,
                      onDestinationSelected: (index) =>
                          _selectBranch(_visibleDestinations[index].branch),
                      labelType: NavigationRailLabelType.all,
                      leading: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.lg,
                        ),
                        child: Column(
                          children: [
                            const Icon(AppIcons.brand, size: 32),
                            const SizedBox(height: AppSpacing.lg),
                            FloatingActionButton.small(
                              key: const ValueKey('quick-add-menu'),
                              heroTag: 'quick-add-rail',
                              tooltip: 'Thêm nhanh',
                              onPressed: () => _openQuickAddSheet(context, ref),
                              child: const Icon(AppIcons.plus),
                            ),
                          ],
                        ),
                      ),
                      destinations: [
                        for (final destination in _visibleDestinations)
                          NavigationRailDestination(
                            icon: Icon(destination.icon),
                            selectedIcon: Icon(
                              destination.selected,
                              color: _destinationColor(
                                destination.branch,
                                Theme.of(context).brightness,
                              ),
                            ),
                            label: Text(
                              destination.label,
                              style: destination.branch == currentBranch
                                  ? TextStyle(
                                      color: _destinationColor(
                                        destination.branch,
                                        Theme.of(context).brightness,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                  ],
                  Expanded(child: navigationShell),
                ],
              ),
            ),
            bottomNavigationBar: showRail
                ? null
                : _FloatingNavigationBar(
                    currentBranch: currentBranch,
                    destinations: _visibleDestinations,
                    onSelect: _selectBranch,
                    onQuickAdd: () => _openQuickAddSheet(context, ref),
                  ),
          );
        },
      ),
    );
  }
}

/// iOS-style floating Liquid Glass capsule tab bar with live backdrop blur,
/// diagonal specular rim highlights, top meniscus sheen, and raised liquid
/// lens selection pill.
class _FloatingNavigationBar extends StatelessWidget {
  const _FloatingNavigationBar({
    required this.currentBranch,
    required this.destinations,
    required this.onSelect,
    required this.onQuickAdd,
  });

  final int currentBranch;
  final List<
    ({
      int branch,
      String label,
      IconData icon,
      IconData selected,
      ValueKey<String> key,
    })
  >
  destinations;
  final ValueChanged<int> onSelect;
  final VoidCallback onQuickAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    const capsuleRadius = BorderRadius.all(Radius.circular(38));

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final style = theme.textTheme.labelSmall?.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w600,
          );
          var height = 68.0;
          for (final label in [
            ...destinations.map((d) => d.label),
            'Thêm món',
          ]) {
            final painter =
                TextPainter(
                  text: TextSpan(text: label, style: style),
                  maxLines: 2,
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                )..layout(
                  maxWidth:
                      (constraints.maxWidth / (destinations.length + 1) - 8)
                          .clamp(1, double.infinity),
                );
            final needed = painter.height + 50;
            if (needed > height) height = needed;
            painter.dispose();
          }

          return Container(
            height: height,
            decoration: BoxDecoration(
              borderRadius: capsuleRadius,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.44 : 0.09),
                  blurRadius: 24,
                  blurStyle: BlurStyle.outer,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: (isDark
                          ? const Color(0xFF7B9CFF)
                          : const Color(0xFFA8C5FF))
                      .withValues(alpha: isDark ? 0.08 : 0.14),
                  blurRadius: 16,
                  blurStyle: BlurStyle.outer,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: capsuleRadius,
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                child: CustomPaint(
                  foregroundPainter: _LiquidGlassRimPainter(isDark: isDark),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: capsuleRadius,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        stops: const [0.0, 0.48, 1.0],
                        colors: isDark
                            ? [
                                const Color(0xFF363B4E).withValues(alpha: 0.56),
                                const Color(0xFF181B26).withValues(alpha: 0.44),
                                const Color(0xFF2B3042).withValues(alpha: 0.52),
                              ]
                            : [
                                Colors.white.withValues(alpha: 0.66),
                                const Color(0xFFF3F6FF).withValues(alpha: 0.46),
                                Colors.white.withValues(alpha: 0.60),
                              ],
                      ),
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 5,
                        ),
                        child: Row(
                          children: [
                            for (final destination in destinations.take(2))
                              Expanded(
                                child: _NavigationButton(
                                  key: destination.key,
                                  label: destination.label,
                                  icon: currentBranch == destination.branch
                                      ? destination.selected
                                      : destination.icon,
                                  selected: currentBranch == destination.branch,
                                  selectedColor: _destinationColor(
                                    destination.branch,
                                    theme.brightness,
                                  ),
                                  onTap: () => onSelect(destination.branch),
                                ),
                              ),
                            Expanded(
                              child: _NavigationButton(
                                key: const ValueKey('quick-add-menu'),
                                label: 'Thêm món',
                                icon: AppIcons.plusBold,
                                selected: false,
                                actionColor: AppFeatureVisual.nutrition
                                    .foreground(theme.brightness),
                                onTap: onQuickAdd,
                              ),
                            ),
                            for (final destination in destinations.skip(2))
                              Expanded(
                                child: _NavigationButton(
                                  key: destination.key,
                                  label: destination.label,
                                  icon: currentBranch == destination.branch
                                      ? destination.selected
                                      : destination.icon,
                                  selected: currentBranch == destination.branch,
                                  selectedColor: _destinationColor(
                                    destination.branch,
                                    theme.brightness,
                                  ),
                                  onTap: () => onSelect(destination.branch),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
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

class _NavigationButton extends StatelessWidget {
  const _NavigationButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.actionColor,
    this.selectedColor,
    super.key,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final Color? actionColor;
  final Color? selectedColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final inactiveColor = isDark
        ? const Color(0xFFD5DAE6).withValues(alpha: 0.82)
        : const Color(0xFF2B303C).withValues(alpha: 0.78);
    final color =
        actionColor ??
        (selected
            ? selectedColor ?? theme.colorScheme.primary
            : inactiveColor);

    return Semantics(
      selected: selected,
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(32),
        splashColor: color.withValues(alpha: 0.12),
        highlightColor: Colors.transparent,
        child: Center(
          child: actionColor != null
              ? ExcludeSemantics(
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDark
                            ? const [Color(0xFFF7F9FC), Color(0xFFDCE3F0)]
                            : const [Color(0xFF2C303D), Color(0xFF12141C)],
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(
                          alpha: isDark ? 0.85 : 0.28,
                        ),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.36 : 0.22,
                          ),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Subtle top-left liquid glass lens reflection on '+' orb
                        Positioned(
                          top: 3,
                          left: 7,
                          right: 7,
                          height: 16,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.white.withValues(
                                    alpha: isDark ? 0.65 : 0.26,
                                  ),
                                  Colors.white.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Icon(
                          icon,
                          size: 24,
                          color: isDark
                              ? const Color(0xFF12141C)
                              : Colors.white,
                        ),
                      ],
                    ),
                  ),
                )
              : AnimatedContainer(
                  key: ValueKey('navigation-indicator-$label'),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: double.infinity,
                  height: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? (isDark
                              ? Colors.white.withValues(alpha: 0.15)
                              : Colors.white.withValues(alpha: 0.82))
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(32),
                    border: selected
                        ? Border.all(
                            color: Colors.white.withValues(
                              alpha: isDark ? 0.28 : 0.96,
                            ),
                            width: 1.1,
                          )
                        : null,
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.24 : 0.07,
                              ),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        icon,
                        color: color,
                        size: 22,
                        applyTextScaling: false,
                      ),
                      const SizedBox(height: 2),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10.5,
                            height: 1.1,
                            color: color,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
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

/// Draws the signature iOS Liquid Glass optical rim: diagonal bright specular
/// edges (top-left & bottom-right), subtle prismatic chromatic tint at sides,
/// and a curved inner top meniscus sheen.
class _LiquidGlassRimPainter extends CustomPainter {
  const _LiquidGlassRimPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final radius = Radius.circular(size.height / 2);
    final rrect = RRect.fromRectAndRadius(rect.deflate(0.65), radius);

    // 1. Diagonal optical specular rim border
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.30, 0.52, 0.75, 1.0],
        colors: isDark
            ? [
                Colors.white.withValues(alpha: 0.46),
                const Color(0xFF9BB8FF).withValues(alpha: 0.18),
                Colors.white.withValues(alpha: 0.08),
                const Color(0xFFD7B4FF).withValues(alpha: 0.18),
                Colors.white.withValues(alpha: 0.34),
              ]
            : [
                Colors.white.withValues(alpha: 0.98),
                const Color(0xFFD6E6FF).withValues(alpha: 0.55),
                Colors.white.withValues(alpha: 0.35),
                const Color(0xFFEBD9FF).withValues(alpha: 0.55),
                Colors.white.withValues(alpha: 0.90),
              ],
      ).createShader(rect);
    canvas.drawRRect(rrect, rimPaint);

    // 2. Inner top convex meniscus highlight (signature liquid surface tension)
    final topSheenRect = Rect.fromLTWH(
      size.height * 0.42,
      1.6,
      (size.width - size.height * 0.84).clamp(0, size.width),
      2.2,
    );
    if (topSheenRect.width > 0) {
      final sheenPaint = Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.0),
            Colors.white.withValues(alpha: isDark ? 0.30 : 0.85),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(topSheenRect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(topSheenRect, const Radius.circular(2)),
        sheenPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassRimPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class _QuickAddSheet extends StatelessWidget {
  const _QuickAddSheet({
    required this.onAddMeal,
    required this.onScanBarcode,
    required this.onScanPhoto,
    required this.onAskAi,
    required this.onAddWater,
    required this.onRecipeSuggest,
    required this.onAddActivity,
    required this.onWeight,
    required this.onCreateFood,
  });

  final VoidCallback onAddMeal;
  final VoidCallback onScanBarcode;
  final VoidCallback onScanPhoto;
  final VoidCallback onAskAi;
  final VoidCallback onAddWater;
  final VoidCallback onRecipeSuggest;
  final VoidCallback onAddActivity;
  final VoidCallback onWeight;
  final VoidCallback onCreateFood;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final sheetBg = isDark ? const Color(0xFF171522) : Colors.white;
    final cardBg = isDark ? const Color(0xFF232132) : const Color(0xFFF3F4F8);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.14),
                    blurRadius: 28,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top 4 colorful quick tiles (matching reference)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _QuickAddColorTile(
                          key: const ValueKey('quick-add-meal'),
                          color: const Color(0xFFF8CE5B),
                          icon: AppIcons.searchBold,
                          label: 'Ghi lại\nbữa ăn',
                          onTap: onAddMeal,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickAddColorTile(
                          key: const ValueKey('quick-add-barcode'),
                          color: const Color(0xFF5C9AFF),
                          icon: AppIcons.scanBarcodeBold,
                          label: 'Quét mã\nvạch',
                          onTap: onScanBarcode,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickAddColorTile(
                          key: const ValueKey('quick-add-photo'),
                          color: const Color(0xFF66C46B),
                          icon: AppIcons.sparklesFill,
                          label: 'Nhận diện\nmón ăn',
                          onTap: onScanPhoto,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickAddColorTile(
                          key: const ValueKey('quick-add-ai'),
                          color: const Color(0xFFF18374),
                          icon: AppIcons.botMessageSquare,
                          label: 'Hỏi trợ lý\nAI',
                          onTap: onAskAi,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  // 2-column action cards (without "Tạo công thức" & "Chỉ số sức khỏe")
                  Row(
                    children: [
                      Expanded(
                        child: _QuickAddActionCard(
                          key: const ValueKey('quick-add-water'),
                          background: cardBg,
                          icon: AppIcons.dropFill,
                          iconColor: isDark
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF2563EB),
                          label: 'Uống nước',
                          onTap: onAddWater,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _QuickAddActionCard(
                          key: const ValueKey('quick-add-recipe-suggest'),
                          background: cardBg,
                          icon: AppIcons.sparklesFill,
                          iconColor: isDark
                              ? const Color(0xFFA97DFF)
                              : const Color(0xFF7C4DFF),
                          label: 'Gợi ý công thức',
                          badge: 'BETA',
                          onTap: onRecipeSuggest,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _QuickAddActionCard(
                          key: const ValueKey('quick-add-activity'),
                          background: cardBg,
                          icon: AppIcons.flameFill,
                          iconColor: isDark
                              ? const Color(0xFFFB923C)
                              : const Color(0xFFEA580C),
                          label: 'Ghi lại hoạt động',
                          onTap: onAddActivity,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _QuickAddActionCard(
                          key: const ValueKey('quick-add-weight'),
                          background: cardBg,
                          icon: AppIcons.scale,
                          iconColor: isDark
                              ? const Color(0xFF4ADE80)
                              : const Color(0xFF16A34A),
                          label: 'Cân nặng',
                          onTap: onWeight,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _QuickAddActionCard(
                    key: const ValueKey('quick-add-create-food'),
                    background: cardBg,
                    icon: AppIcons.bowlFood,
                    iconColor: isDark
                        ? const Color(0xFFF5B433)
                        : const Color(0xFFD98A00),
                    label: 'Tạo thực phẩm',
                    onTap: onCreateFood,
                  ),
                ],
              ),
            ),
            // Centered circular close button
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Material(
                color: const Color(0xFF9C72FF),
                shape: const CircleBorder(),
                elevation: 4,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const ValueKey('quick-add-close'),
                  onTap: () => Navigator.of(context).pop(),
                  child: const SizedBox(
                    width: 54,
                    height: 54,
                    child: Icon(AppIcons.x, color: Colors.white, size: 24),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAddColorTile extends StatelessWidget {
  const _QuickAddColorTile({
    required this.color,
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 56,
            width: double.infinity,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: const Color(0xFF141418), size: 25),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAddActionCard extends StatelessWidget {
  const _QuickAddActionCard({
    required this.background,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
    this.badge,
    super.key,
  });

  final Color background;
  final IconData icon;
  final Color iconColor;
  final String label;
  final String? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, color: iconColor, size: 23),
                  if (badge != null)
                    Positioned(
                      right: -12,
                      top: -10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white : const Color(0xFF141418),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          badge!,
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                            color: isDark ? const Color(0xFF141418) : Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
