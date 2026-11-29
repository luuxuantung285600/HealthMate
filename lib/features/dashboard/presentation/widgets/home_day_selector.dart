import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/local_date_key.dart';
import '../../../nutrition/models/nutrition_models.dart';
import 'calorie_macro_ring.dart';

class HomeDaySelector extends StatelessWidget {
  const HomeDaySelector({
    required this.day,
    required this.today,
    required this.onSelected,
    this.dayTotals = const {},
    super.key,
  });

  final DateTime day, today;
  final ValueChanged<DateTime> onSelected;

  /// Recorded nutrition totals per local `yyyy-MM-dd` dateKey for the visible week.
  final Map<String, NutritionTotals> dayTotals;

  @override
  Widget build(BuildContext context) {
    final monday = DateTime(day.year, day.month, day.day - day.weekday + 1);
    final current = DateUtils.isSameDay(day, today);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${current ? 'HÔM NAY, ' : ''}${day.day} THG ${day.month}',
                  key: const ValueKey('home-selected-date'),
                  semanticsLabel: DateFormat(
                    'EEEE, d MMMM yyyy',
                    'vi',
                  ).format(day),
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: .3,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (!current)
                TextButton(
                  key: const ValueKey('home-return-today'),
                  onPressed: () => onSelected(today),
                  child: const Text('Về hôm nay'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(1);
              final fitsAllSeven = scale <= 1.25 && constraints.maxWidth >= 260;
              if (fitsAllSeven) {
                final slotWidth = constraints.maxWidth / 7;
                final circleSize = (slotWidth - 6).clamp(34.0, 44.0);
                return Row(
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: _dayButton(
                          context,
                          DateTime(monday.year, monday.month, monday.day + i),
                          i,
                          slotWidth,
                          circleSize,
                        ),
                      ),
                  ],
                );
              }
              final circleSize = math.max(42.0, 30 * scale);
              final itemWidth = math.max(
                constraints.maxWidth / 7,
                circleSize + 6,
              );
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < 7; i++)
                      _dayButton(
                        context,
                        DateTime(monday.year, monday.month, monday.day + i),
                        i,
                        itemWidth,
                        circleSize,
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _dayButton(
    BuildContext context,
    DateTime date,
    int index,
    double width,
    double circleSize,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final selected = DateUtils.isSameDay(day, date);
    final maxDate = DateTime(today.year + 1, today.month, today.day);
    final enabled = !date.isAfter(maxDate) && date.year >= 2020;
    final dateKey = localDateKey(date);
    final totals = dayTotals[dateKey];
    final dateLabel = DateFormat('EEEE, dd/MM/yyyy', 'vi').format(date);

    return Semantics(
      selected: selected,
      button: true,
      enabled: enabled,
      label: dateLabel,
      child: Tooltip(
        message: dateLabel,
        child: SizedBox(
          width: width,
          child: InkWell(
            key: ValueKey('home-week-$dateKey'),
            onTap: enabled ? () => onSelected(date) : null,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Rounded-square weekday chip ("bo vuông các thứ")
                  ExcludeSemantics(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? scheme.onSurface
                            : (isDark
                                  ? const Color(0xFF1A1D24)
                                  : const Color(0xFFF1F3F8)),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: selected
                              ? scheme.onSurface
                              : scheme.outlineVariant.withValues(
                                  alpha: isDark ? 0.55 : 0.7,
                                ),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'][index],
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          color: selected
                              ? (isDark ? Colors.black : Colors.white)
                              : enabled
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Circular day badge with macro-colored arc ring ("bo tròn các ngày")
                  ExcludeSemantics(
                    child: CustomPaint(
                      painter: _DayMacroRingPainter(
                        totals: totals,
                        selected: selected,
                        trackColor: isDark
                            ? const Color(0xFF262A35)
                            : const Color(0xFFEBEFF5),
                        selectedTrackColor: isDark
                            ? Colors.white.withValues(alpha: 0.35)
                            : const Color(0xFFCFD6E4),
                      ),
                      child: Container(
                        width: circleSize,
                        height: circleSize,
                        margin: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selected
                              ? (isDark
                                    ? const Color(0xFF222633)
                                    : Colors.white)
                              : (isDark
                                    ? const Color(0xFF14171E)
                                    : const Color(0xFFF8FAFC)),
                          boxShadow: selected && !isDark
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.06),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${date.day}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: selected
                                ? scheme.onSurface
                                : enabled
                                ? scheme.onSurface
                                : scheme.onSurfaceVariant.withValues(
                                    alpha: 0.45,
                                  ),
                          ),
                        ),
                      ),
                    ),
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

class _DayMacroRingPainter extends CustomPainter {
  const _DayMacroRingPainter({
    required this.totals,
    required this.selected,
    required this.trackColor,
    required this.selectedTrackColor,
  });

  final NutritionTotals? totals;
  final bool selected;
  final Color trackColor;
  final Color selectedTrackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.shortestSide / 2 - 1.5).clamp(0, double.infinity),
    );
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = selected ? 2.4 : 2.0
      ..color = selected ? selectedTrackColor : trackColor;
    canvas.drawArc(rect, 0, math.pi * 2, false, trackPaint);

    final t = totals;
    if (t == null || t.kcal <= 0) return;

    final carbsE = t.carbsKnown ? math.max(0.0, t.carbsG * 4) : 0.0;
    final proteinE = t.proteinKnown ? math.max(0.0, t.proteinG * 4) : 0.0;
    final fatE = t.fatKnown ? math.max(0.0, t.fatG * 9) : 0.0;
    final sum = carbsE + proteinE + fatE;
    if (sum <= 0) return;

    // Sort dominant macro first so the primary nutrient stands out cleanly,
    // while still showing secondary macros when substantial.
    final entries = [
      (energy: carbsE, color: HomeMacroColors.carbs),
      (energy: proteinE, color: HomeMacroColors.protein),
      (energy: fatE, color: HomeMacroColors.fat),
    ].where((e) => e.energy / sum >= 0.08).toList()
      ..sort((a, b) => b.energy.compareTo(a.energy));

    if (entries.isEmpty) return;

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    // Total colored arc spans ~62% of the circle (clean, airy look like the reference)
    // when 1 macro dominates, or up to ~82% when multiple macros are balanced.
    final totalSweep = entries.length == 1 ? math.pi * 0.95 : math.pi * 1.45;
    final gap = entries.length > 1 ? 0.18 : 0.0;
    var start = -math.pi * 0.78;
    final visibleSum = entries.fold(0.0, (acc, e) => acc + e.energy);

    for (final entry in entries) {
      final share = entry.energy / visibleSum;
      final sweep = math.max(0.14, totalSweep * share - gap);
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        arcPaint..color = entry.color,
      );
      start += sweep + gap;
    }
  }

  @override
  bool shouldRepaint(_DayMacroRingPainter oldDelegate) =>
      totals != oldDelegate.totals ||
      selected != oldDelegate.selected ||
      trackColor != oldDelegate.trackColor ||
      selectedTrackColor != oldDelegate.selectedTrackColor;
}
