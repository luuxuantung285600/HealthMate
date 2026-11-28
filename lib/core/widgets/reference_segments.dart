import 'package:flutter/material.dart';

class ReferenceSegments extends StatelessWidget {
  const ReferenceSegments({required this.items, super.key});
  final List<({String label, bool selected, VoidCallback onTap, Key key})>
  items;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final theme = Theme.of(context);
      final isDark = theme.brightness == Brightness.dark;
      final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
      final activeBg = isDark ? const Color(0xFF282D3E) : Colors.white;
      final activeFg = isDark
          ? const Color(0xFFF5F6FA)
          : const Color(0xFF111318);
      final inactiveFg = isDark
          ? const Color(0xFF9CA3AF)
          : const Color(0xFF6B7280);

      final children = [
        for (final item in items)
          Semantics(
            selected: item.selected,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(
                color: item.selected ? activeBg : Colors.transparent,
                borderRadius: BorderRadius.circular(13),
                boxShadow: item.selected && !isDark
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: TextButton(
                key: item.key,
                onPressed: item.onTap,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  minimumSize: const Size(48, 44),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: Text(
                  item.label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12.5,
                    fontWeight: item.selected
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: item.selected ? activeFg : inactiveFg,
                  ),
                ),
              ),
            ),
          ),
      ];
      return large
          ? Wrap(spacing: 6, runSpacing: 6, children: children)
          : Row(
              children: [for (final child in children) Expanded(child: child)],
            );
    },
  );
}
