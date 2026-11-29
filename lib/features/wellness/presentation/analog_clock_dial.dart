import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Interactive analog clock dial inspired by classic stopwatch/alarm dials:
/// - Outer ring adjusts minutes (0..59)
/// - Inner ring adjusts hours (0..23 / 12h face)
/// Dragging or tapping anywhere on the dial updates the time smoothly.
class InteractiveAnalogClockDial extends StatelessWidget {
  const InteractiveAnalogClockDial({
    required this.hour,
    required this.minute,
    required this.onChanged,
    this.size = 248,
    super.key,
  });

  final int hour;
  final int minute;
  final void Function(int hour, int minute) onChanged;
  final double size;

  void _handleTouch(Offset localPos, double radius) {
    final center = Offset(radius, radius);
    final delta = localPos - center;
    final dist = delta.distance;
    if (dist < 8) return;

    // Angle in radians starting from 12 o'clock (top) going clockwise
    var angle = math.atan2(delta.dx, -delta.dy);
    if (angle < 0) angle += math.pi * 2;

    if (dist < radius * 0.52) {
      // Inner ring -> adjust hour (preserve AM/PM half-day)
      final h12 = ((angle / (math.pi * 2)) * 12).round() % 12;
      final isPm = hour >= 12;
      final newHour = isPm ? (h12 == 0 ? 12 : h12 + 12) : h12;
      onChanged(newHour % 24, minute);
    } else {
      // Outer ring -> adjust minute
      final m = ((angle / (math.pi * 2)) * 60).round() % 60;
      onChanged(hour, m);
    }
  }

  @override
  Widget build(BuildContext context) {
    final radius = size / 2;
    return GestureDetector(
      onTapDown: (d) => _handleTouch(d.localPosition, radius),
      onPanStart: (d) => _handleTouch(d.localPosition, radius),
      onPanUpdate: (d) => _handleTouch(d.localPosition, radius),
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _AnalogClockPainter(
            hour: hour,
            minute: minute,
            isDark: Theme.of(context).brightness == Brightness.dark,
          ),
        ),
      ),
    );
  }
}

class _AnalogClockPainter extends CustomPainter {
  const _AnalogClockPainter({
    required this.hour,
    required this.minute,
    required this.isDark,
  });

  final int hour;
  final int minute;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final center = Offset(r, r);

    // Outer dial face
    canvas.drawCircle(
      center,
      r - 2,
      Paint()..color = isDark ? const Color(0xFF19191D) : const Color(0xFFF3F4F8),
    );
    canvas.drawCircle(
      center,
      r - 2,
      Paint()
        ..color = isDark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.black.withValues(alpha: 0.08)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    final tickMuted = isDark
        ? Colors.white.withValues(alpha: 0.35)
        : Colors.black.withValues(alpha: 0.28);
    final tickStrong = isDark ? Colors.white : const Color(0xFF111318);

    // 60 outer minute ticks + 5-minute numbers (60, 5, 10, ..., 55)
    for (var i = 0; i < 60; i++) {
      final angle = (i / 60) * math.pi * 2 - math.pi / 2;
      final isMajor = i % 5 == 0;
      final outerR = r - 7;
      final innerR = outerR - (isMajor ? 8 : 4.5);
      canvas.drawLine(
        Offset(
          center.dx + math.cos(angle) * innerR,
          center.dy + math.sin(angle) * innerR,
        ),
        Offset(
          center.dx + math.cos(angle) * outerR,
          center.dy + math.sin(angle) * outerR,
        ),
        Paint()
          ..color = isMajor ? tickStrong : tickMuted
          ..strokeWidth = isMajor ? 2.0 : 1.0
          ..strokeCap = StrokeCap.round,
      );

      if (isMajor) {
        final label = i == 0 ? '60' : '$i';
        final textR = r - 30;
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: tickStrong,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(
            center.dx + math.cos(angle) * textR - tp.width / 2,
            center.dy + math.sin(angle) * textR - tp.height / 2,
          ),
        );
      }
    }

    // Inner 12-hour sub-ring (matching Image 2 inner ring)
    final subR = r * 0.43;
    for (var i = 0; i < 60; i++) {
      final angle = (i / 60) * math.pi * 2 - math.pi / 2;
      final isHour = i % 5 == 0;
      canvas.drawLine(
        Offset(
          center.dx + math.cos(angle) * (subR - (isHour ? 5 : 3)),
          center.dy + math.sin(angle) * (subR - (isHour ? 5 : 3)),
        ),
        Offset(
          center.dx + math.cos(angle) * subR,
          center.dy + math.sin(angle) * subR,
        ),
        Paint()
          ..color = tickMuted
          ..strokeWidth = isHour ? 1.5 : 0.8,
      );
    }
    for (var h = 1; h <= 12; h++) {
      final angle = (h / 12) * math.pi * 2 - math.pi / 2;
      final labelR = subR - 14;
      final tp = TextPainter(
        text: TextSpan(
          text: '$h',
          style: TextStyle(
            color: isDark
                ? Colors.white.withValues(alpha: 0.6)
                : Colors.black.withValues(alpha: 0.55),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(
          center.dx + math.cos(angle) * labelR - tp.width / 2,
          center.dy + math.sin(angle) * labelR - tp.height / 2,
        ),
      );
    }

    // Hour hand (white/high-contrast, shorter)
    final hourFraction = ((hour % 12) + minute / 60.0) / 12.0;
    final hourAngle = hourFraction * math.pi * 2 - math.pi / 2;
    canvas.drawLine(
      center,
      Offset(
        center.dx + math.cos(hourAngle) * (r * 0.48),
        center.dy + math.sin(hourAngle) * (r * 0.48),
      ),
      Paint()
        ..color = tickStrong
        ..strokeWidth = 4.2
        ..strokeCap = StrokeCap.round,
    );

    // Minute hand (vivid blue, matching Image 2)
    final minuteAngle = (minute / 60.0) * math.pi * 2 - math.pi / 2;
    canvas.drawLine(
      center,
      Offset(
        center.dx + math.cos(minuteAngle) * (r - 18),
        center.dy + math.sin(minuteAngle) * (r - 18),
      ),
      Paint()
        ..color = const Color(0xFF2979FF)
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round,
    );

    // Center pivot
    canvas.drawCircle(center, 6, Paint()..color = const Color(0xFF2979FF));
    canvas.drawCircle(center, 2.5, Paint()..color = tickStrong);
  }

  @override
  bool shouldRepaint(_AnalogClockPainter old) =>
      old.hour != hour || old.minute != minute || old.isDark != isDark;
}
