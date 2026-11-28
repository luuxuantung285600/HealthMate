import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../wellness/models/wellness_models.dart';

/// Compact vertical stack of 3 rounded horizontal-rectangle cards for
/// Steps, Water, and Sleep with domain-matched gradients in Light and Dark mode.
class HomeWellnessCards extends StatelessWidget {
  const HomeWellnessCards({
    required this.steps,
    required this.stepsLoading,
    required this.waterMl,
    required this.waterLoading,
    required this.waterActionLoading,
    required this.onQuickAddWater,
    required this.onOpenWater,
    required this.sleepLog,
    required this.sleepLoading,
    required this.onOpenSteps,
    required this.onOpenSleep,
    super.key,
  });

  final int? steps;
  final bool stepsLoading;
  final int waterMl;
  final bool waterLoading;
  final bool waterActionLoading;
  final VoidCallback onQuickAddWater;
  final VoidCallback onOpenWater;
  final SleepLog? sleepLog;
  final bool sleepLoading;
  final VoidCallback onOpenSteps;
  final VoidCallback onOpenSleep;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final integer = NumberFormat.decimalPattern('vi');
    final sleepText = sleepLoading
        ? '—'
        : sleepLog == null
        ? 'Chưa ghi'
        : _formatSleep(sleepLog!.duration);
    final sleepRatio = sleepLog == null
        ? 0.0
        : (sleepLog!.duration.inMinutes / 480.0).clamp(0.0, 1.0);
    final stepRatio = steps == null ? 0.0 : (steps! / 8000.0).clamp(0.0, 1.0);
    final waterRatio = waterLoading ? 0.0 : (waterMl / 2000.0).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Steps — Fresh Mint / Emerald-Teal gradient
        _CompactWellnessBanner(
          key: const ValueKey('today-steps-card'),
          onTap: onOpenSteps,
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: isDark
                ? const [Color(0xFF0D2F23), Color(0xFF144735)]
                : const [Color(0xFFDBF8E8), Color(0xFFB5EED3)],
          ),
          borderColor: isDark
              ? const Color(0xFF1F664D)
              : const Color(0xFF9DE3C4),
          icon: AppIcons.walkFill,
          iconColor: isDark
              ? const Color(0xFF6EE7B7)
              : const Color(0xFF0F7A54),
          title: 'Bước chân',
          value: stepsLoading
              ? '—'
              : steps == null
              ? 'Chưa ghi'
              : integer.format(steps),
          unit: stepsLoading || steps == null ? null : 'bước',
          valueColor: isDark ? Colors.white : const Color(0xFF0C241B),
          visual: CustomPaint(
            painter: _StepsGaugePainter(
              progress: stepRatio,
              activeColor: isDark
                  ? const Color(0xFF5EEAD4)
                  : const Color(0xFF0F7A54),
              inactiveColor: isDark
                  ? Colors.white.withValues(alpha: 0.22)
                  : Colors.white.withValues(alpha: 0.78),
            ),
          ),
        ),
        const SizedBox(height: 10),
        // 2. Water — Ocean-Cyan / Sky-Blue gradient
        _CompactWellnessBanner(
          key: const ValueKey('today-water-card'),
          onTap: onOpenWater,
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: isDark
                ? const [Color(0xFF0A2B3F), Color(0xFF124563)]
                : const [Color(0xFFD6F2FF), Color(0xFFA8E3FF)],
          ),
          borderColor: isDark
              ? const Color(0xFF1E5F82)
              : const Color(0xFF94D9FA),
          icon: AppIcons.dropFill,
          iconColor: isDark
              ? const Color(0xFF7DD3FC)
              : const Color(0xFF0284C7),
          title: 'Nước uống',
          value: waterLoading ? '—' : integer.format(waterMl),
          unit: waterLoading ? null : 'ml',
          valueColor: isDark ? Colors.white : const Color(0xFF0B2433),
          action: Material(
            color: isDark
                ? Colors.white.withValues(alpha: 0.16)
                : Colors.white.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const ValueKey('dashboard-quick-water'),
              onTap: waterActionLoading ? null : onQuickAddWater,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Text(
                  '+250 ml',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? const Color(0xFFBAE6FD)
                        : const Color(0xFF0369A1),
                  ),
                ),
              ),
            ),
          ),
          visual: CustomPaint(
            painter: _WaterWavePainter(
              progress: waterRatio,
              waveColor: isDark
                  ? const Color(0xFF38BDF8).withValues(alpha: 0.42)
                  : Colors.white.withValues(alpha: 0.78),
              lineColor: isDark
                  ? const Color(0xFF7DD3FC)
                  : const Color(0xFF0284C7),
            ),
          ),
        ),
        const SizedBox(height: 10),
        // 3. Sleep — Twilight-Indigo / Deep Violet gradient
        _CompactWellnessBanner(
          key: const ValueKey('today-sleep-card'),
          onTap: onOpenSleep,
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: isDark
                ? const [Color(0xFF1D163A), Color(0xFF2E225B)]
                : const [Color(0xFFE9E2FF), Color(0xFFD3C4FF)],
          ),
          borderColor: isDark
              ? const Color(0xFF443382)
              : const Color(0xFFC2B0FF),
          icon: AppIcons.moonFill,
          iconColor: isDark
              ? const Color(0xFFC4B5FD)
              : const Color(0xFF6D28D9),
          title: 'Giấc ngủ',
          value: sleepText,
          valueColor: isDark ? Colors.white : const Color(0xFF1D1538),
          visual: CustomPaint(
            painter: _SleepBarsPainter(
              progress: sleepRatio,
              activeColor: isDark
                  ? const Color(0xFFA78BFA)
                  : const Color(0xFF6D28D9),
              trackColor: isDark
                  ? Colors.white.withValues(alpha: 0.22)
                  : Colors.white.withValues(alpha: 0.8),
            ),
          ),
        ),
      ],
    );
  }
}

String _formatSleep(Duration d) {
  final hours = d.inHours;
  final minutes = d.inMinutes.remainder(60);
  if (hours == 0) return '${minutes}p';
  if (minutes == 0) return '${hours}g';
  return '${hours}g ${minutes}p';
}

class _CompactWellnessBanner extends StatelessWidget {
  const _CompactWellnessBanner({
    required this.gradient,
    required this.borderColor,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.valueColor,
    required this.visual,
    required this.onTap,
    this.unit,
    this.action,
    super.key,
  });

  final Gradient gradient;
  final Color borderColor;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;
  final String? unit;
  final Color valueColor;
  final Widget visual;
  final VoidCallback onTap;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.4;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: borderColor.withValues(alpha: isDark ? 0.75 : 0.65),
            width: 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.14)
                        : Colors.white.withValues(alpha: 0.78),
                  ),
                  child: Icon(icon, size: 20, color: iconColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.82)
                              : const Color(0xFF334155),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Flexible(
                                child: Text(
                                  value,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: valueColor,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              if (unit != null) ...[
                                const SizedBox(width: 4),
                                Text(
                                  unit!,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? Colors.white70
                                        : const Color(0xFF475569),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          ?action,
                        ],
                      ),
                    ],
                  ),
                ),
                if (!largeText) ...[
                  const SizedBox(width: 8),
                  SizedBox(width: 88, height: 46, child: visual),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StepsGaugePainter extends CustomPainter {
  const _StepsGaugePainter({
    required this.progress,
    required this.activeColor,
    required this.inactiveColor,
  });

  final double progress;
  final Color activeColor;
  final Color inactiveColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.94);
    final outerR = math.min(size.width * 0.48, size.height * 0.88);
    final innerR = outerR * 0.56;
    const ticks = 18;
    final activeTicks = (progress * ticks).round().clamp(0, ticks);
    final paint = Paint()
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < ticks; i++) {
      final angle = math.pi + (i / (ticks - 1)) * math.pi;
      paint.color = i < activeTicks ? activeColor : inactiveColor;
      final dir = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(center + dir * innerR, center + dir * outerR, paint);
    }
  }

  @override
  bool shouldRepaint(_StepsGaugePainter oldDelegate) =>
      progress != oldDelegate.progress ||
      activeColor != oldDelegate.activeColor ||
      inactiveColor != oldDelegate.inactiveColor;
}

class _WaterWavePainter extends CustomPainter {
  const _WaterWavePainter({
    required this.progress,
    required this.waveColor,
    required this.lineColor,
  });

  final double progress;
  final Color waveColor;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final baseY = size.height * (0.7 - progress * 0.3);
    final path = Path()..moveTo(0, size.height);
    const steps = 20;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = t * size.width;
      final y =
          baseY +
          math.sin(t * math.pi * 2.4 + 0.5) * 4.5 +
          math.cos(t * math.pi * 1.1) * 2.0;
      path.lineTo(x, y);
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = waveColor);

    final linePath = Path();
    Offset? dotPoint;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = t * size.width;
      final y =
          baseY +
          math.sin(t * math.pi * 2.4 + 0.5) * 4.5 +
          math.cos(t * math.pi * 1.1) * 2.0;
      if (i == 0) {
        linePath.moveTo(x, y);
      } else {
        linePath.lineTo(x, y);
      }
      if (i == (steps * 0.68).round()) dotPoint = Offset(x, y);
    }
    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    if (dotPoint != null) {
      canvas.drawCircle(dotPoint, 3.6, Paint()..color = Colors.white);
      canvas.drawCircle(
        dotPoint,
        3.6,
        Paint()
          ..color = lineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }
  }

  @override
  bool shouldRepaint(_WaterWavePainter oldDelegate) =>
      progress != oldDelegate.progress ||
      waveColor != oldDelegate.waveColor ||
      lineColor != oldDelegate.lineColor;
}

class _SleepBarsPainter extends CustomPainter {
  const _SleepBarsPainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
  });

  final double progress;
  final Color activeColor;
  final Color trackColor;

  static const _pattern = [
    0.55,
    0.74,
    0.64,
    0.48,
    0.84,
    0.78,
    0.62,
    0.9,
    0.72,
    0.58,
    0.82,
    0.68,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final count = _pattern.length;
    final spacing = size.width / (count - 1);
    final activeBars = progress > 0
        ? (progress * count).ceil().clamp(1, count)
        : 0;
    final trackPaint = Paint()
      ..color = trackColor
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    final activePaint = Paint()
      ..color = activeColor
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < count; i++) {
      final x = i * spacing;
      final barTop = size.height * (1 - _pattern[i] * 0.72);
      final barBottom = size.height - 5;
      canvas.drawLine(Offset(x, barTop), Offset(x, barBottom), trackPaint);
      if (i < activeBars) {
        final fillTop = barBottom - (barBottom - barTop) * 0.65;
        canvas.drawLine(Offset(x, fillTop), Offset(x, barBottom), activePaint);
      }
      canvas.drawCircle(
        Offset(x, size.height - 1.5),
        1.5,
        Paint()..color = i < activeBars ? activeColor : trackColor,
      );
    }
  }

  @override
  bool shouldRepaint(_SleepBarsPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      activeColor != oldDelegate.activeColor ||
      trackColor != oldDelegate.trackColor;
}
