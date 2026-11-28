import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/reference_palette.dart';
import '../../models/calorie_ring_data.dart';

/// Vibrant macro ring colors matching the Home calorie-macro split design.
abstract final class HomeMacroColors {
  static const carbs = Color(0xFFFF7A6B);
  static const protein = Color(0xFF59C1FF);
  static const fat = Color(0xFFD95BFF);
  static const badge = Color(0xFF6C5CE7);

  /// Ordered [protein, carbs, fat] to align with [CalorieRingData.shares].
  static const ringOrder = [protein, carbs, fat];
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(
      painter: CalorieMacroRingPainter(
        progress: data.progress,
        shares: data.shares,
        track: isDark
            ? const Color(0xFF262A34)
            : const Color(0xFFF0F2F7),
        fallback: Theme.of(context).colorScheme.onSurfaceVariant,
        palette: ReferencePalette.macros(context),
        segmentColors: segmentColors ?? HomeMacroColors.ringOrder,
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
    this.palette = ReferencePalette.lightMacros,
    this.segmentColors,
  });
  final double progress;
  final List<double> shares;
  final Color track, fallback;
  final MacroPalette palette;
  final List<Color>? segmentColors;

  static const colors = [
    ReferencePalette.protein,
    ReferencePalette.carb,
    ReferencePalette.fat,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 12.0;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.shortestSide / 2 - strokeWidth / 2 - 2)
          .clamp(0, double.infinity),
    );
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawArc(rect, 0, math.pi * 2, false, trackPaint);

    if (progress <= 0) return;

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    var start = -math.pi / 2;
    final sweep = math.pi * 2 * progress;
    if (!shares.any((share) => share > 0)) {
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        arcPaint..color = fallback,
      );
      return;
    }

    final activeCount = shares.where((s) => s > 0).length;
    final gap = activeCount > 1 ? 0.12 : 0.0;
    final paletteColors = segmentColors ?? palette.colors;

    for (var i = 0; i < shares.length; i++) {
      final share = shares[i];
      if (share <= 0) continue;
      final part = sweep * share;
      final drawSweep = math.max(0.02, part - gap);
      canvas.drawArc(
        rect,
        start + gap / 2,
        drawSweep,
        false,
        arcPaint..color = paletteColors[i % paletteColors.length],
      );
      start += part;
    }
  }

  @override
  bool shouldRepaint(CalorieMacroRingPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      !listEquals(shares, oldDelegate.shares) ||
      track != oldDelegate.track ||
      palette != oldDelegate.palette ||
      !listEquals(segmentColors, oldDelegate.segmentColors) ||
      fallback != oldDelegate.fallback;
}
