import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../profile/presentation/profile_stats_screens.dart';

/// 4 circular illustrated stat shortcuts moved into the Progress tab:
/// Dinh dưỡng | Tập luyện | Số bước | Cân nặng.
class ProgressStatShortcutsRow extends StatelessWidget {
  const ProgressStatShortcutsRow({super.key});

  void _open(BuildContext context, Widget screen) {
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _StatShortcutItem(
          key: const ValueKey('progress-shortcut-nutrition'),
          label: 'Dinh dưỡng',
          gradient: const [Color(0xFFFFF7CC), Color(0xFFFDE08D)],
          shadowColor: const Color(0xFF4A2E05),
          illustration: const _SaladBowlIcon(),
          onTap: () => _open(context, const ProfileNutritionReportScreen()),
        ),
        _StatShortcutItem(
          key: const ValueKey('progress-shortcut-workout'),
          label: 'Tập luyện',
          gradient: const [Color(0xFFFFE4EC), Color(0xFFF9C5D5)],
          shadowColor: const Color(0xFF3A1230),
          illustration: const _DiagonalDumbbellIcon(),
          onTap: () => _open(context, const ProfileActivityStatsScreen()),
        ),
        _StatShortcutItem(
          key: const ValueKey('progress-shortcut-steps'),
          label: 'Số bước',
          gradient: const [Color(0xFFDCFFE8), Color(0xFFA7F3C9)],
          shadowColor: const Color(0xFF14103B),
          illustration: const _RunningShoeIcon(),
          onTap: () => _open(context, const ProfileStepsStatsScreen()),
        ),
        _StatShortcutItem(
          key: const ValueKey('progress-shortcut-weight'),
          label: 'Cân nặng',
          gradient: const [Color(0xFFE0F4FF), Color(0xFFB5E2FA)],
          shadowColor: const Color(0xFF112240),
          illustration: const _BathroomScaleIcon(),
          onTap: () => _open(context, const ProfileWeightStatsScreen()),
        ),
      ],
    );
  }
}

class _StatShortcutItem extends StatelessWidget {
  const _StatShortcutItem({
    super.key,
    required this.label,
    required this.gradient,
    required this.shadowColor,
    required this.illustration,
    required this.onTap,
  });

  final String label;
  final List<Color> gradient;
  final Color shadowColor;
  final Widget illustration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(
            children: [
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: gradient,
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      bottom: 9,
                      child: CustomPaint(
                        size: const Size(34, 7.5),
                        painter: _IconGroundShadowPainter(color: shadowColor),
                      ),
                    ),
                    Transform.translate(
                      offset: const Offset(0, -3),
                      child: SizedBox(width: 35, height: 35, child: illustration),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconGroundShadowPainter extends CustomPainter {
  const _IconGroundShadowPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawOval(
      rect.inflate(1.2),
      Paint()
        ..color = color.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0),
    );
    canvas.drawOval(
      rect,
      Paint()..color = color.withValues(alpha: 0.78),
    );
  }

  @override
  bool shouldRepaint(covariant _IconGroundShadowPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _SaladBowlIcon extends StatelessWidget {
  const _SaladBowlIcon();
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _SaladBowlPainter());
}

class _SaladBowlPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawCircle(
      Offset(w * 0.34, h * 0.42),
      w * 0.20,
      Paint()..color = const Color(0xFF4CAF50),
    );
    canvas.drawCircle(
      Offset(w * 0.54, h * 0.36),
      w * 0.22,
      Paint()..color = const Color(0xFF66BB6A),
    );
    canvas.drawCircle(
      Offset(w * 0.70, h * 0.44),
      w * 0.17,
      Paint()..color = const Color(0xFF43A047),
    );
    canvas.drawCircle(
      Offset(w * 0.42, h * 0.42),
      w * 0.11,
      Paint()..color = const Color(0xFFEF5350),
    );
    canvas.drawCircle(
      Offset(w * 0.62, h * 0.44),
      w * 0.09,
      Paint()..color = const Color(0xFFFFB74D),
    );
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.32),
      w * 0.07,
      Paint()..color = const Color(0xFFFFCA28),
    );

    final rim = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.10, h * 0.49, w * 0.80, h * 0.10),
      Radius.circular(w * 0.05),
    );
    canvas.drawRRect(rim, Paint()..color = const Color(0xFFFB8C00));

    final bowlPath = Path()
      ..moveTo(w * 0.13, h * 0.56)
      ..lineTo(w * 0.87, h * 0.56)
      ..quadraticBezierTo(w * 0.84, h * 0.88, w * 0.50, h * 0.88)
      ..quadraticBezierTo(w * 0.16, h * 0.88, w * 0.13, h * 0.56)
      ..close();
    canvas.drawPath(bowlPath, Paint()..color = const Color(0xFFFFA726));

    final shadePath = Path()
      ..moveTo(w * 0.50, h * 0.56)
      ..lineTo(w * 0.87, h * 0.56)
      ..quadraticBezierTo(w * 0.84, h * 0.88, w * 0.50, h * 0.88)
      ..close();
    canvas.drawPath(
      shadePath,
      Paint()..color = const Color(0xFFF57C00).withValues(alpha: 0.45),
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.34, h * 0.86, w * 0.32, h * 0.07),
        Radius.circular(w * 0.03),
      ),
      Paint()..color = const Color(0xFFE65100),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DiagonalDumbbellIcon extends StatelessWidget {
  const _DiagonalDumbbellIcon();
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _DiagonalDumbbellPainter());
}

class _DiagonalDumbbellPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.save();
    canvas.translate(w / 2, h / 2);
    canvas.rotate(-math.pi / 4);

    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(0, -h * 0.03),
        width: w * 0.94,
        height: h * 0.07,
      ),
      Paint()..color = const Color(0xFFF3EFEF),
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(0, h * 0.03),
        width: w * 0.94,
        height: h * 0.07,
      ),
      Paint()..color = const Color(0xFFDED3CE),
    );

    void drawPlates(double cx, bool isRight) {
      final innerX = isRight ? cx - w * 0.05 : cx + w * 0.05;
      final outerX = isRight ? cx + w * 0.06 : cx - w * 0.06;
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(innerX, -h * 0.14),
          width: w * 0.11,
          height: h * 0.28,
        ),
        Paint()..color = const Color(0xFF424283),
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(innerX, h * 0.14),
          width: w * 0.11,
          height: h * 0.28,
        ),
        Paint()..color = const Color(0xFF33336B),
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(outerX, -h * 0.10),
          width: w * 0.10,
          height: h * 0.20,
        ),
        Paint()..color = const Color(0xFF353570),
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(outerX, h * 0.10),
          width: w * 0.10,
          height: h * 0.20,
        ),
        Paint()..color = const Color(0xFF242450),
      );
    }

    drawPlates(-w * 0.26, false);
    drawPlates(w * 0.26, true);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RunningShoeIcon extends StatelessWidget {
  const _RunningShoeIcon();
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _RunningShoePainter());
}

class _RunningShoePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final collar = Path()
      ..moveTo(w * 0.40, h * 0.28)
      ..lineTo(w * 0.47, h * 0.12)
      ..lineTo(w * 0.70, h * 0.12)
      ..lineTo(w * 0.61, h * 0.36)
      ..close();
    canvas.drawPath(collar, Paint()..color = const Color(0xFF93C5FD));

    final upper = Path()
      ..moveTo(w * 0.18, h * 0.52)
      ..lineTo(w * 0.39, h * 0.22)
      ..lineTo(w * 0.60, h * 0.34)
      ..lineTo(w * 0.68, h * 0.62)
      ..lineTo(w * 0.84, h * 0.78)
      ..lineTo(w * 0.58, h * 0.78)
      ..close();
    canvas.drawPath(upper, Paint()..color = const Color(0xFF0099FF));

    final toe = Path()
      ..moveTo(w * 0.64, h * 0.61)
      ..quadraticBezierTo(w * 0.80, h * 0.63, w * 0.84, h * 0.78)
      ..lineTo(w * 0.58, h * 0.78)
      ..close();
    canvas.drawPath(toe, Paint()..color = const Color(0xFF0055FF));

    final mid = Path()
      ..moveTo(w * 0.16, h * 0.55)
      ..lineTo(w * 0.60, h * 0.78)
      ..lineTo(w * 0.56, h * 0.83)
      ..lineTo(w * 0.13, h * 0.60)
      ..close();
    canvas.drawPath(mid, Paint()..color = const Color(0xFF0055FF));

    final sole = Path()
      ..moveTo(w * 0.12, h * 0.60)
      ..lineTo(w * 0.58, h * 0.83)
      ..lineTo(w * 0.86, h * 0.83)
      ..quadraticBezierTo(w * 0.88, h * 0.89, w * 0.80, h * 0.90)
      ..lineTo(w * 0.56, h * 0.90)
      ..lineTo(w * 0.10, h * 0.66)
      ..quadraticBezierTo(w * 0.08, h * 0.62, w * 0.12, h * 0.60)
      ..close();
    canvas.drawPath(sole, Paint()..color = const Color(0xFF93C5FD));

    final lacePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = h * 0.055
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.57, h * 0.39),
      Offset(w * 0.64, h * 0.39),
      lacePaint,
    );
    canvas.drawLine(
      Offset(w * 0.59, h * 0.48),
      Offset(w * 0.66, h * 0.48),
      lacePaint,
    );
    canvas.drawLine(
      Offset(w * 0.62, h * 0.57),
      Offset(w * 0.69, h * 0.57),
      lacePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BathroomScaleIcon extends StatelessWidget {
  const _BathroomScaleIcon();
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _BathroomScalePainter());
}

class _BathroomScalePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.08, h * 0.08, w * 0.84, h * 0.84),
        Radius.circular(w * 0.14),
      ),
      Paint()..color = const Color(0xFFFBAA29),
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.18, h * 0.25, w * 0.64, h * 0.58),
        Radius.circular(w * 0.06),
      ),
      Paint()..color = const Color(0xFFFFE1AD),
    );

    final bezel = Path()
      ..moveTo(w * 0.22, h * 0.24)
      ..lineTo(w * 0.78, h * 0.24)
      ..lineTo(w * 0.67, h * 0.45)
      ..lineTo(w * 0.33, h * 0.45)
      ..close();
    canvas.drawPath(bezel, Paint()..color = const Color(0xFFFBAA29));

    final dial = Path()
      ..moveTo(w * 0.31, h * 0.26)
      ..quadraticBezierTo(w * 0.50, h * 0.14, w * 0.69, h * 0.26)
      ..lineTo(w * 0.62, h * 0.38)
      ..lineTo(w * 0.38, h * 0.38)
      ..close();
    canvas.drawPath(dial, Paint()..color = const Color(0xFFECEEEF));

    canvas.drawLine(
      Offset(w * 0.50, h * 0.36),
      Offset(w * 0.50, h * 0.24),
      Paint()
        ..color = const Color(0xFF6B7280)
        ..strokeWidth = w * 0.045
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.38),
        width: w * 0.13,
        height: h * 0.11,
      ),
      math.pi,
      math.pi,
      true,
      Paint()..color = const Color(0xFFEF4444),
    );

    canvas.drawLine(
      Offset(w * 0.50, h * 0.54),
      Offset(w * 0.50, h * 0.76),
      Paint()
        ..color = const Color(0xFF6B7280)
        ..strokeWidth = w * 0.045
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
