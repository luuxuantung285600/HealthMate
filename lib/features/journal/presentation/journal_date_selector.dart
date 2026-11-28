import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/app_inset_panel.dart';

class JournalDateSelector extends StatelessWidget {
  const JournalDateSelector({
    required this.date,
    required this.onPrevious,
    required this.onNext,
    required this.onPick,
    super.key,
  });

  final DateTime date;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final previous = DateTime(date.year, date.month, date.day - 1);
    final next = DateTime(date.year, date.month, date.day + 1);
    final today = DateUtils.isSameDay(date, DateTime.now());
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final activeBg = isDark ? const Color(0xFF282D3E) : Colors.white;
    final activeFg = isDark ? const Color(0xFFF5F6FA) : const Color(0xFF111318);
    final mutedFg = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);

    return AppInsetPanel(
      padding: const EdgeInsets.all(5),
      child: Row(
        children: [
          Expanded(
            child: TextButton(
              key: const ValueKey('journal-previous-day'),
              onPressed: onPrevious,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 44),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              child: Text(
                DateFormat('dd/MM').format(previous),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: mutedFg,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: activeBg,
                borderRadius: BorderRadius.circular(13),
                boxShadow: isDark
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
              ),
              child: TextButton(
                key: const ValueKey('journal-pick-date'),
                onPressed: onPick,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: Text(
                  '${today ? 'Hôm nay · ' : ''}${DateFormat('dd/MM/yyyy').format(date)}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: activeFg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: TextButton(
              key: const ValueKey('journal-next-day'),
              onPressed: onNext,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 44),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              child: Text(
                DateFormat('dd/MM').format(next),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: onNext == null ? theme.disabledColor : mutedFg,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
