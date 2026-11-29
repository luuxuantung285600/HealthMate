import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../journal/presentation/journal_nutrition_overview.dart';
import '../../../../core/theme/reference_palette.dart';
import '../../models/calorie_ring_data.dart';

/// Unified macro colors shared across Home, Meal cards, and Journal (Wao standard).
abstract final class HomeMacroColors {
  static const protein = Color(0xFFE04848);
  static const carbs = Color(0xFF2D74EE);
  static const fat = Color(0xFFD98A00);
  static const badge = Color(0xFF7C4DFF);

  /// Ordered [protein, carbs, fat] to align with [CalorieRingData.shares].
  static const ringOrder = [protein, carbs, fat];

  static List<Color> ringOrderFor(Brightness brightness) => [
    JournalMacroColors.protein(brightness),
    JournalMacroColors.carbs(brightness),
    JournalMacroColors.fat(brightness),
  ];
}

/// The gray track remains visible for the part of the goal not yet recorded.
class CalorieMacroRing extends StatelessWidget {
  const CalorieMacroRing({
    required this.data,
    required this.child,
    this.segmentColors,
    super.key,
  });
  final CalorieRingData data;
  final Widget child;
  final List<Color>? segmentColors;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    return CustomPaint(
      painter: CalorieMacroRingPainter(
        progress: data.progress,
        shares: data.shares,
        track: isDark
            ? const Color(0xFF262A34)
            : const Color(0xFFEAEDF4),
        dividerColor: isDark ? const Color(0xFF16181F) : Colors.white,
        fallback: Theme.of(context).colorScheme.onSurfaceVariant,
        palette: ReferencePalette.macros(context),
        segmentColors:
            segmentColors ?? HomeMacroColors.ringOrderFor(brightness),
      ),
      child: child,
    );
  }
}

class CalorieMacroRingPainter extends CustomPainter {
  const CalorieMacroRingPainter({
    required this.progress,
    required this.shares,
    required this.track,
    required this.fallback,
    this.dividerColor = Colors.white,
    this.palette = ReferencePalette.lightMacros,
    this.segmentColors,
  });
  final double progress;
  final List<double> shares;
  final Color track, fallback, dividerColor;
  final MacroPalette palette;
  final List<Color>? segmentColors;

  static const colors = [
    ReferencePalette.protein,
    ReferencePalette.carb,
    ReferencePalette.fat,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final diameter = size.shortestSide;
    final strokeWidth = (diameter * 0.21).clamp(18.0, 28.0);
    final center = size.center(Offset.zero);
    final radius = (diameter / 2 - strokeWidth / 2 - 1).clamp(
      0.0,
      double.infinity,
    );
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt
      ..color = track;
    canvas.drawArc(rect, 0, math.pi * 2, false, trackPaint);

    if (progress <= 0) return;

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    var start = -math.pi / 2;
    final clampedProgress = progress.clamp(0.0, 1.0);
    final sweep = math.pi * 2 * clampedProgress;

    final dividerAngles = <double>[];

    if (!shares.any((share) => share > 0)) {
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        arcPaint..color = fallback,
      );
      if (clampedProgress < 0.999) {
        dividerAngles.addAll([start, start + sweep]);
      }
    } else {
      final paletteColors = segmentColors ?? palette.colors;
      final activeSegments = <({double sweep, Color color})>[];
      for (var i = 0; i < shares.length; i++) {
        final share = shares[i];
        if (share <= 0) continue;
        activeSegments.add((
          sweep: sweep * share,
          color: paletteColors[i % paletteColors.length],
        ));
      }

      for (final seg in activeSegments) {
        dividerAngles.add(start);
        canvas.drawArc(
          rect,
          start,
          seg.sweep,
          false,
          arcPaint..color = seg.color,
        );
        start += seg.sweep;
      }
      if (clampedProgress < 0.999) {
        dividerAngles.add(start);
      } else if (activeSegments.length <= 1) {
        dividerAngles.clear();
      }
    }

    if (dividerAngles.isNotEmpty) {
      final innerR = (radius - strokeWidth / 2 - 1).clamp(0.0, double.infinity);
      final outerR = radius + strokeWidth / 2 + 1;
      final dividerPaint = Paint()
        ..color = dividerColor
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.butt;
      for (final angle in dividerAngles) {
        final cosA = math.cos(angle);
        final sinA = math.sin(angle);
        canvas.drawLine(
          Offset(center.dx + cosA * innerR, center.dy + sinA * innerR),
          Offset(center.dx + cosA * outerR, center.dy + sinA * outerR),
          dividerPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(CalorieMacroRingPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      !listEquals(shares, oldDelegate.shares) ||
      track != oldDelegate.track ||
      dividerColor != oldDelegate.dividerColor ||
      palette != oldDelegate.palette ||
      !listEquals(segmentColors, oldDelegate.segmentColors) ||
      fallback != oldDelegate.fallback;
}
