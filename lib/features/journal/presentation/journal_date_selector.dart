import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_icons.dart';

class JournalDateSelector extends StatelessWidget {
  const JournalDateSelector({
    required this.date,
    required this.onPrevious,
    required this.onNext,
    required this.onPick,
    this.trailing,
    super.key,
  });

  final DateTime date;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onPick;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.isSameDay(date, DateTime.now());
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final activeFg = isDark ? const Color(0xFFF5F6FA) : const Color(0xFF111318);
    final mutedFg = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
    final dividerCol = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.08);

    return Container(
      padding: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: dividerCol)),
      ),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('journal-previous-day'),
            tooltip: 'Ngày trước',
            onPressed: onPrevious,
            icon: Icon(AppIcons.chevronLeft, color: activeFg, size: 22),
          ),
          Expanded(
            child: InkWell(
              key: const ValueKey('journal-pick-date'),
              borderRadius: BorderRadius.circular(12),
              onTap: onPick,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  today ? 'Hôm nay' : DateFormat('dd/MM/yyyy').format(date),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: activeFg,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('journal-next-day'),
            tooltip: 'Ngày sau',
            onPressed: onNext,
            icon: Icon(
              AppIcons.chevronRight,
              color: onNext == null ? theme.disabledColor : mutedFg,
              size: 22,
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 4),
            trailing!,
          ],
        ],
      ),
    );
  }
}
