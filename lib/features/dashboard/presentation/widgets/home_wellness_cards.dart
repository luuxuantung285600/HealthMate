import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../wellness/models/wellness_models.dart';

/// Compact vertical stack of 3 illustrated rounded horizontal banners for
/// Steps (winding trail + running shoes icon), Water (glass of water), and
/// Sleep (crescent moon, stars & night hills).
class HomeWellnessCards extends StatelessWidget {
  const HomeWellnessCards({
    required this.steps,
    required this.stepsLoading,
    required this.waterMl,
    required this.waterLoading,
    required this.waterActionLoading,
    required this.onQuickAddWater,
    this.onOpenWater,
    required this.sleepLog,
    required this.sleepLoading,
    this.sleepActiveStart,
    this.sleepActionLoading = false,
    this.onToggleSleepTimer,
    this.onOpenSteps,
    this.onOpenSleep,
    super.key,
  });

  final int? steps;
  final bool stepsLoading;
  final int waterMl;
  final bool waterLoading;
  final bool waterActionLoading;
  final VoidCallback onQuickAddWater;
  final VoidCallback? onOpenWater;
  final SleepLog? sleepLog;
  final bool sleepLoading;
  final DateTime? sleepActiveStart;
  final bool sleepActionLoading;
  final VoidCallback? onToggleSleepTimer;
  final VoidCallback? onOpenSteps;
  final VoidCallback? onOpenSleep;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final integer = NumberFormat.decimalPattern('vi');
    final sleepText = sleepLoading
        ? '—'
        : sleepLog == null
        ? 'Chưa ghi'
        : _formatSleep(sleepLog!.duration);
    final waterRatio = waterLoading ? 0.25 : (waterMl / 2000.0).clamp(0.18, 0.92);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Steps — Deep Forest Green + Running Shoes icon + Winding Trail scene
        _CompactWellnessBanner(
          key: const ValueKey('today-steps-card'),
          onTap: onOpenSteps,
          gradient: const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF132D26), Color(0xFF1E493E), Color(0xFF285C4E)],
          ),
          borderColor: isDark
              ? const Color(0xFF3A7B68)
              : const Color(0xFF2B6153),
          leadingBadge: CustomPaint(
            size: const Size(24, 24),
            painter: _RunningShoesIconPainter(color: const Color(0xFFB5F2D6)),
          ),
          title: 'Bước chân',
          titleColor: const Color(0xFFBBDCD0),
          value: stepsLoading
              ? '—'
              : steps == null
              ? 'Chưa ghi'
              : integer.format(steps),
          unit: stepsLoading || steps == null ? null : 'bước',
          visualWidth: 112,
          visualHeight: 68,
          visual: const CustomPaint(painter: _WindingTrailPainter()),
        ),
        const SizedBox(height: 10),
        // 2. Water — Deep Ocean Blue + Water Drop icon + Glass of Water scene
        _CompactWellnessBanner(
          key: const ValueKey('today-water-card'),
          onTap: onOpenWater,
          gradient: const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF102A3E), Color(0xFF17415C), Color(0xFF215875)],
          ),
          borderColor: isDark
              ? const Color(0xFF367799)
              : const Color(0xFF275F7C),
          leadingBadge: CustomPaint(
            size: const Size(22, 22),
            painter: _WaterDropIconPainter(
              fillColor: const Color(0xFF9EE4FF),
              highlightColor: const Color(0xFF17415C),
            ),
          ),
          title: 'Nước uống',
          titleColor: const Color(0xFFB7D9EB),
          value: waterLoading ? '—' : integer.format(waterMl),
          unit: waterLoading ? null : 'ml',
          action: Material(
            color: const Color(0xFFE2F5FF),
            borderRadius: BorderRadius.circular(999),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const ValueKey('dashboard-quick-water'),
              onTap: waterActionLoading ? null : onQuickAddWater,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                child: Text(
                  '+250 ml',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF154B6A),
                  ),
                ),
              ),
            ),
          ),
          visualWidth: 74,
          visualHeight: 64,
          visual: CustomPaint(
            painter: _WaterGlassPainter(fillLevel: waterRatio),
          ),
        ),
        const SizedBox(height: 10),
        // 3. Sleep — Deep Midnight Indigo + Moon icon + Moon & Night Hills scene
        _CompactWellnessBanner(
          key: const ValueKey('today-sleep-card'),
          onTap: onOpenSleep,
          gradient: const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF181C38), Color(0xFF222A52), Color(0xFF2C3A6E)],
          ),
          borderColor: isDark
              ? const Color(0xFF475799)
              : const Color(0xFF323F73),
          leadingBadge: const Icon(
            AppIcons.moonFill,
            size: 21,
            color: Color(0xFFC8B9FF),
          ),
          title: sleepActiveStart != null ? 'Giấc ngủ · Đang đếm' : 'Giấc ngủ',
          titleColor: const Color(0xFFC1C9E6),
          value: sleepText,
          valueWidget: sleepActiveStart == null
              ? null
              : _LiveSleepElapsedText(
                  startedAt: sleepActiveStart!,
                  color: Colors.white,
                ),
          action: onToggleSleepTimer == null
              ? null
              : Material(
                  color: sleepActiveStart != null
                      ? const Color(0xFFFDE68A)
                      : const Color(0xFFECE6FF),
                  borderRadius: BorderRadius.circular(999),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const ValueKey('dashboard-sleep-timer'),
                    onTap: sleepActionLoading ? null : onToggleSleepTimer,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            sleepActiveStart != null
                                ? AppIcons.circleStop
                                : AppIcons.play,
                            size: 13,
                            color: sleepActiveStart != null
                                ? const Color(0xFF2D1E00)
                                : const Color(0xFF4B3587),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            sleepActiveStart != null ? 'Kết thúc' : 'Bắt đầu',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: sleepActiveStart != null
                                      ? const Color(0xFF2D1E00)
                                      : const Color(0xFF4B3587),
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          clipVisualToBottom: true,
          visualWidth: 114,
          visualHeight: 74,
          visual: const CustomPaint(painter: _NightMoonHillsPainter()),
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

class _LiveSleepElapsedText extends StatefulWidget {
  const _LiveSleepElapsedText({required this.startedAt, required this.color});

  final DateTime startedAt;
  final Color color;

  @override
  State<_LiveSleepElapsedText> createState() => _LiveSleepElapsedTextState();
}

class _LiveSleepElapsedTextState extends State<_LiveSleepElapsedText> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatElapsed(Duration d) {
    final safe = d.isNegative ? Duration.zero : d;
    final hours = safe.inHours;
    final minutes = safe.inMinutes.remainder(60);
    final seconds = safe.inSeconds.remainder(60);
    if (hours > 0) {
      return '${hours}g ${minutes.toString().padLeft(2, '0')}p';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = DateTime.now().difference(widget.startedAt);
    return Text(
      _formatElapsed(elapsed),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: widget.color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

class _CompactWellnessBanner extends StatelessWidget {
  const _CompactWellnessBanner({
    required this.gradient,
    required this.borderColor,
    required this.leadingBadge,
    required this.title,
    required this.titleColor,
    required this.value,
    required this.visual,
    required this.onTap,
    this.visualWidth = 96,
    this.visualHeight = 64,
    this.clipVisualToBottom = false,
    this.valueWidget,
    this.unit,
    this.action,
    super.key,
  });

  final Gradient gradient;
  final Color borderColor;
  final Widget leadingBadge;
  final String title;
  final Color titleColor;
  final String value;
  final Widget? valueWidget;
  final String? unit;
  final Widget visual;
  final double visualWidth;
  final double visualHeight;
  final bool clipVisualToBottom;
  final VoidCallback? onTap;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.4;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: borderColor.withValues(alpha: 0.55),
            width: 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            children: [
              if (!largeText)
                Positioned(
                  right: clipVisualToBottom ? 0 : 12,
                  bottom: clipVisualToBottom ? 0 : null,
                  top: clipVisualToBottom ? 0 : 0,
                  child: Align(
                    alignment: clipVisualToBottom
                        ? Alignment.bottomRight
                        : Alignment.centerRight,
                    child: SizedBox(
                      width: visualWidth,
                      height: visualHeight,
                      child: visual,
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  14,
                  14,
                  largeText ? 14 : (visualWidth * 0.82),
                  14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.11),
                      ),
                      alignment: Alignment.center,
                      child: leadingBadge,
                    ),
                    const SizedBox(width: 13),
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
                              color: titleColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Flexible(
                                    child:
                                        valueWidget ??
                                        Text(
                                          value,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.titleLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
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
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                            color: titleColor,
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
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Crisp running sneaker pair icon for the Steps badge.
class _RunningShoesIconPainter extends CustomPainter {
  const _RunningShoesIconPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final backShoePaint = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;
    final frontShoePaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final detailPaint = Paint()
      ..color = const Color(0xFF15342C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    // Back shoe silhouette (offset slightly up-left for a dynamic pair look)
    final backShoe = Path()
      ..moveTo(w * 0.10, h * 0.50)
      ..lineTo(w * 0.16, h * 0.24)
      ..quadraticBezierTo(w * 0.28, h * 0.34, w * 0.42, h * 0.26)
      ..lineTo(w * 0.62, h * 0.38)
      ..quadraticBezierTo(w * 0.78, h * 0.40, w * 0.78, h * 0.50)
      ..close();
    canvas.drawPath(backShoe, backShoePaint);

    // Front running shoe body
    final shoe = Path()
      ..moveTo(w * 0.14, h * 0.74)
      ..lineTo(w * 0.20, h * 0.44)
      ..quadraticBezierTo(w * 0.34, h * 0.55, w * 0.48, h * 0.45)
      ..lineTo(w * 0.70, h * 0.59)
      ..quadraticBezierTo(w * 0.90, h * 0.61, w * 0.90, h * 0.74)
      ..quadraticBezierTo(w * 0.90, h * 0.80, w * 0.82, h * 0.80)
      ..lineTo(w * 0.20, h * 0.80)
      ..quadraticBezierTo(w * 0.14, h * 0.80, w * 0.14, h * 0.74)
      ..close();
    canvas.drawPath(shoe, frontShoePaint);

    // Midsole stripe
    canvas.drawLine(
      Offset(w * 0.18, h * 0.74),
      Offset(w * 0.86, h * 0.74),
      detailPaint,
    );
    // Two crisp shoelaces
    canvas.drawLine(
      Offset(w * 0.50, h * 0.52),
      Offset(w * 0.56, h * 0.56),
      detailPaint..strokeWidth = 1.2,
    );
    canvas.drawLine(
      Offset(w * 0.57, h * 0.57),
      Offset(w * 0.63, h * 0.61),
      detailPaint,
    );
  }

  @override
  bool shouldRepaint(_RunningShoesIconPainter oldDelegate) =>
      color != oldDelegate.color;
}

/// Crisp water droplet with inner curved highlight.
class _WaterDropIconPainter extends CustomPainter {
  const _WaterDropIconPainter({
    required this.fillColor,
    required this.highlightColor,
  });

  final Color fillColor;
  final Color highlightColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final drop = Path()
      ..moveTo(w * 0.50, h * 0.08)
      ..cubicTo(w * 0.50, h * 0.08, w * 0.86, h * 0.48, w * 0.86, h * 0.66)
      ..arcToPoint(
        Offset(w * 0.14, h * 0.66),
        radius: Radius.circular(w * 0.36),
      )
      ..cubicTo(w * 0.14, h * 0.48, w * 0.50, h * 0.08, w * 0.50, h * 0.08)
      ..close();
    canvas.drawPath(drop, Paint()..color = fillColor);

    final sheen = Path()
      ..moveTo(w * 0.66, h * 0.62)
      ..quadraticBezierTo(w * 0.65, h * 0.76, w * 0.53, h * 0.80);
    canvas.drawPath(
      sheen,
      Paint()
        ..color = highlightColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_WaterDropIconPainter oldDelegate) =>
      fillColor != oldDelegate.fillColor ||
      highlightColor != oldDelegate.highlightColor;
}

/// Winding S-curve trail with dashed centerline, grassy hill, and two leaf trees.
class _WindingTrailPainter extends CustomPainter {
  const _WindingTrailPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Soft grassy ground mound
    final ground = Path()
      ..moveTo(w * 0.06, h * 0.90)
      ..cubicTo(w * 0.08, h * 0.72, w * 0.32, h * 0.68, w * 0.56, h * 0.67)
      ..cubicTo(w * 0.82, h * 0.66, w * 0.98, h * 0.76, w * 0.96, h * 0.89)
      ..cubicTo(w * 0.92, h * 0.97, w * 0.10, h * 0.97, w * 0.06, h * 0.90)
      ..close();
    canvas.drawPath(ground, Paint()..color = const Color(0xFF336A5A));

    // Winding S-curve path tapering toward the horizon dot
    final road = Path()
      ..moveTo(w * 0.18, h * 0.92)
      ..cubicTo(w * 0.22, h * 0.65, w * 0.56, h * 0.64, w * 0.64, h * 0.50)
      ..cubicTo(w * 0.70, h * 0.39, w * 0.44, h * 0.34, w * 0.46, h * 0.22)
      ..cubicTo(w * 0.48, h * 0.15, w * 0.56, h * 0.12, w * 0.57, h * 0.10)
      ..lineTo(w * 0.58, h * 0.10)
      ..cubicTo(w * 0.56, h * 0.14, w * 0.52, h * 0.17, w * 0.53, h * 0.22)
      ..cubicTo(w * 0.54, h * 0.30, w * 0.82, h * 0.35, w * 0.76, h * 0.52)
      ..cubicTo(w * 0.70, h * 0.68, w * 0.44, h * 0.72, w * 0.44, h * 0.92)
      ..close();
    canvas.drawPath(road, Paint()..color = const Color(0xFFAADBC0));

    // Horizon destination dot
    canvas.drawCircle(
      Offset(w * 0.575, h * 0.10),
      2.2,
      Paint()..color = const Color(0xFFCFF2DF),
    );

    // Subtle dashed centerline segments along the winding road
    final dashPaint = Paint()
      ..color = const Color(0xFF4F8471)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    final dash1 = Path()
      ..moveTo(w * 0.31, h * 0.87)
      ..quadraticBezierTo(w * 0.35, h * 0.75, w * 0.46, h * 0.70);
    final dash2 = Path()
      ..moveTo(w * 0.56, h * 0.64)
      ..quadraticBezierTo(w * 0.67, h * 0.58, w * 0.70, h * 0.49);
    final dash3 = Path()
      ..moveTo(w * 0.67, h * 0.39)
      ..quadraticBezierTo(w * 0.60, h * 0.34, w * 0.54, h * 0.31);
    canvas.drawPath(dash1, dashPaint);
    canvas.drawPath(dash2, dashPaint);
    canvas.drawPath(dash3, dashPaint);

    // Two stylized leaf trees (left & right)
    _drawLeafTree(canvas, Offset(w * 0.22, h * 0.56), 13, 18);
    _drawLeafTree(canvas, Offset(w * 0.86, h * 0.68), 10, 14);

    // Tiny grass tufts
    final grassPaint = Paint()
      ..color = const Color(0xFF79B49D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.14, h * 0.74),
      Offset(w * 0.125, h * 0.69),
      grassPaint,
    );
    canvas.drawLine(
      Offset(w * 0.14, h * 0.74),
      Offset(w * 0.165, h * 0.70),
      grassPaint,
    );
    canvas.drawLine(
      Offset(w * 0.79, h * 0.84),
      Offset(w * 0.775, h * 0.80),
      grassPaint,
    );
    canvas.drawLine(
      Offset(w * 0.79, h * 0.84),
      Offset(w * 0.81, h * 0.80),
      grassPaint,
    );
  }

  void _drawLeafTree(Canvas canvas, Offset center, double width, double height) {
    final trunkPaint = Paint()
      ..color = const Color(0xFF7AB89F)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(center.dx, center.dy + height * 0.18),
      Offset(center.dx, center.dy + height * 0.65),
      trunkPaint,
    );

    final leaf = Path()
      ..moveTo(center.dx, center.dy - height * 0.55)
      ..cubicTo(
        center.dx + width * 0.62,
        center.dy - height * 0.18,
        center.dx + width * 0.55,
        center.dy + height * 0.28,
        center.dx,
        center.dy + height * 0.28,
      )
      ..cubicTo(
        center.dx - width * 0.55,
        center.dy + height * 0.28,
        center.dx - width * 0.62,
        center.dy - height * 0.18,
        center.dx,
        center.dy - height * 0.55,
      )
      ..close();
    canvas.drawPath(leaf, Paint()..color = const Color(0xFF7AB89F));
    canvas.drawLine(
      Offset(center.dx, center.dy - height * 0.12),
      Offset(center.dx, center.dy + height * 0.18),
      Paint()
        ..color = const Color(0xFF2B6052)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_WindingTrailPainter oldDelegate) => false;
}

/// Translucent glass tumbler filled with water + subtle bubbles and rim highlight.
class _WaterGlassPainter extends CustomPainter {
  const _WaterGlassPainter({required this.fillLevel});

  final double fillLevel;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Ground oval shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.90),
        width: w * 0.68,
        height: h * 0.10,
      ),
      Paint()..color = const Color(0xFF0A2233).withValues(alpha: 0.45),
    );

    final topLeft = Offset(w * 0.22, h * 0.14);
    final topRight = Offset(w * 0.78, h * 0.14);
    final botLeft = Offset(w * 0.28, h * 0.84);
    final botRight = Offset(w * 0.72, h * 0.84);

    // Subtle glass body tint
    final glassBody = Path()
      ..moveTo(topLeft.dx, topLeft.dy)
      ..lineTo(botLeft.dx, botLeft.dy)
      ..quadraticBezierTo(w * 0.50, h * 0.91, botRight.dx, botRight.dy)
      ..lineTo(topRight.dx, topRight.dy)
      ..close();
    canvas.drawPath(
      glassBody,
      Paint()..color = const Color(0xFFBEE9FA).withValues(alpha: 0.14),
    );

    // Water fill clipped inside glass silhouette
    final clamped = fillLevel.clamp(0.18, 0.88);
    final waterTopY = botLeft.dy - (botLeft.dy - topLeft.dy) * clamped;
    canvas.save();
    canvas.clipPath(glassBody);
    final waterPath = Path()
      ..moveTo(w * 0.16, waterTopY)
      ..quadraticBezierTo(w * 0.36, waterTopY + 3.0, w * 0.52, waterTopY)
      ..quadraticBezierTo(w * 0.70, waterTopY - 2.6, w * 0.86, waterTopY + 1.0)
      ..lineTo(w * 0.86, h)
      ..lineTo(w * 0.16, h)
      ..close();
    canvas.drawPath(
      waterPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF7BD8F8), Color(0xFF56BEE6)],
        ).createShader(Rect.fromLTWH(0, waterTopY, w, h - waterTopY)),
    );
    // Water surface highlight line
    final meniscus = Path()
      ..moveTo(w * 0.22, waterTopY)
      ..quadraticBezierTo(w * 0.36, waterTopY + 3.0, w * 0.52, waterTopY)
      ..quadraticBezierTo(w * 0.68, waterTopY - 2.4, w * 0.78, waterTopY + 0.6);
    canvas.drawPath(
      meniscus,
      Paint()
        ..color = const Color(0xFFC8F1FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    // Little water bubbles
    final bubblePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.55);
    canvas.drawCircle(Offset(w * 0.58, h * 0.68), 2.1, bubblePaint);
    canvas.drawCircle(Offset(w * 0.53, h * 0.76), 1.3, bubblePaint);
    canvas.restore();

    // Left glass vertical reflection
    canvas.drawLine(
      Offset(w * 0.30, h * 0.26),
      Offset(w * 0.34, h * 0.76),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.28)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );

    // Glass rim & outline
    final outlinePaint = Paint()
      ..color = const Color(0xFFB3DCED)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    final sides = Path()
      ..moveTo(topLeft.dx, topLeft.dy)
      ..lineTo(botLeft.dx, botLeft.dy)
      ..quadraticBezierTo(w * 0.50, h * 0.91, botRight.dx, botRight.dy)
      ..lineTo(topRight.dx, topRight.dy);
    canvas.drawPath(sides, outlinePaint);

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.14),
        width: topRight.dx - topLeft.dx,
        height: h * 0.13,
      ),
      outlinePaint,
    );
  }

  @override
  bool shouldRepaint(_WaterGlassPainter oldDelegate) =>
      fillLevel != oldDelegate.fillLevel;
}

/// Starry night sky with glowing crescent moon and layered indigo hills.
class _NightMoonHillsPainter extends CustomPainter {
  const _NightMoonHillsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final moonCenter = Offset(w * 0.58, h * 0.36);

    // Soft radial moonlight glow
    canvas.drawCircle(
      moonCenter,
      w * 0.42,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFF2B8).withValues(alpha: 0.24),
            const Color(0xFF93A8F4).withValues(alpha: 0.10),
            Colors.transparent,
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(Rect.fromCircle(center: moonCenter, radius: w * 0.42)),
    );

    // Crescent moon (warm cream-yellow)
    final outerCircle = Path()
      ..addOval(Rect.fromCircle(center: moonCenter, radius: 13.5));
    final cutoutCircle = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(moonCenter.dx + 6.0, moonCenter.dy - 4.0),
          radius: 12.2,
        ),
      );
    final crescent = Path.combine(
      PathOperation.difference,
      outerCircle,
      cutoutCircle,
    );
    canvas.drawPath(crescent, Paint()..color = const Color(0xFFFFF0B3));

    // Four-point sparkling stars
    _drawFourPointStar(canvas, Offset(w * 0.28, h * 0.28), 4.6);
    _drawFourPointStar(canvas, Offset(w * 0.80, h * 0.64), 3.4);

    // Small star dots
    final dotPaint = Paint()..color = const Color(0xFFE0E5FF);
    canvas.drawCircle(Offset(w * 0.10, h * 0.22), 1.3, dotPaint);
    canvas.drawCircle(Offset(w * 0.36, h * 0.14), 1.2, dotPaint);
    canvas.drawCircle(Offset(w * 0.22, h * 0.44), 1.3, dotPaint);
    canvas.drawCircle(Offset(w * 0.78, h * 0.16), 1.2, dotPaint);
    canvas.drawCircle(Offset(w * 0.88, h * 0.44), 1.4, dotPaint);
    canvas.drawCircle(
      Offset(w * 0.72, h * 0.56),
      1.0,
      Paint()..color = const Color(0xFFB5C2F0),
    );

    // Back indigo hill wave
    final backHill = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.84)
      ..quadraticBezierTo(w * 0.18, h * 0.62, w * 0.38, h * 0.78)
      ..quadraticBezierTo(w * 0.58, h * 0.52, w * 0.82, h * 0.76)
      ..quadraticBezierTo(w * 0.92, h * 0.68, w, h * 0.74)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(backHill, Paint()..color = const Color(0xFF39467A));

    // Foreground deep twilight hill wave
    final frontHill = Path()
      ..moveTo(w * 0.04, h)
      ..quadraticBezierTo(w * 0.28, h * 0.76, w * 0.52, h * 0.86)
      ..quadraticBezierTo(w * 0.74, h * 0.70, w, h * 0.84)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(frontHill, Paint()..color = const Color(0xFF22294D));
  }

  void _drawFourPointStar(Canvas canvas, Offset c, double r) {
    final inner = r * 0.28;
    final star = Path();
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final rad = i.isEven ? r : inner;
      final p = Offset(c.dx + math.cos(angle) * rad, c.dy + math.sin(angle) * rad);
      if (i == 0) {
        star.moveTo(p.dx, p.dy);
      } else {
        star.lineTo(p.dx, p.dy);
      }
    }
    star.close();
    canvas.drawPath(star, Paint()..color = const Color(0xFFDCD8FF));
  }

  @override
  bool shouldRepaint(_NightMoonHillsPainter oldDelegate) => false;
}
