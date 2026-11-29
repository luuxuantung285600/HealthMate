import 'package:flutter/material.dart';
import '../theme/app_feature_visuals.dart';
import 'feature_icon_badge.dart';

typedef ReferenceShortcut = ({
  String label,
  String art,
  VoidCallback onTap,
  Key? key,
});

class ReferenceShortcuts extends StatelessWidget {
  const ReferenceShortcuts({required this.entries, super.key});
  final List<ReferenceShortcut> entries;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF191826) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.06);
    return LayoutBuilder(
      builder: (context, c) {
        final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
        final columns = c.maxWidth < 260 ? 2 : 3;
        final width = (c.maxWidth - 10 * (columns - 1)) / columns;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final entry in entries)
              SizedBox(
                width: width,
                child: Material(
                  color: cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(color: borderColor),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: entry.key,
                    onTap: entry.onTap,
                    borderRadius: BorderRadius.circular(18),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 14,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FeatureIconBadge(
                            AppFeatureVisual.fromArtwork(entry.art),
                            size: 44,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            entry.label,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontSize: largeText ? 12.5 : 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
