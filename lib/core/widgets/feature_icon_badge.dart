import 'package:flutter/material.dart';

import '../theme/app_feature_visuals.dart';

/// Decorative feature identity; unified 38x38 soft rounded square across lists.
class FeatureIconBadge extends StatelessWidget {
  const FeatureIconBadge(this.feature, {this.size = 38, super.key});

  final AppFeatureVisual feature;
  final double size;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF222634) : const Color(0xFFF3F4F8),
          borderRadius: BorderRadius.circular(size * 0.29),
        ),
        child: Icon(
          feature.icon,
          color: feature.foreground(brightness),
          size: size * 0.50,
          applyTextScaling: false,
        ),
      ),
    );
  }
}
