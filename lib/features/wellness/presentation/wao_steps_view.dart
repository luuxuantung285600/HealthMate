import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/utils/local_date_key.dart';
import '../models/wellness_models.dart';

enum _StepRange { week, month, sixMonths }

/// Wao-inspired Steps analytics view using HealthMate's clean Light/Dark
/// neutral palette (no purple background glow).
class WaoStepsView extends StatefulWidget {
  const WaoStepsView({
    required this.today,
    required this.history,
    required this.todayDeviceSteps,
    required this.syncSection,
    this.energyCard,
    super.key,
  });

  final DateTime today;
  final List<StepDay> history;
  final int? todayDeviceSteps;
  final Widget syncSection;
  final Widget? energyCard;

  @override
  State<WaoStepsView> createState() => _WaoStepsViewState();
}

class _WaoStepsViewState extends State<WaoStepsView> {
  static const _goalPrefKey = 'healthmate_daily_step_goal';
  static const _green = Color(0xFF5CCB65);
  static const _dayLabels = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  _StepRange _range = _StepRange.week;
  int _offset = 0;
  int _dailyGoal = 5000;

  @override
  void initState() {
    super.initState();
    _loadGoal();
  }

  Future<void> _loadGoal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getInt(_goalPrefKey);
      if (saved != null && saved >= 1000 && mounted) {
        setState(() => _dailyGoal = saved);
      }
    } catch (_) {}
  }

  Future<void> _saveGoal(int goal) async {
    setState(() => _dailyGoal = goal);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_goalPrefKey, goal);
    } catch (_) {}
  }

  Map<String, int> _mergedStepsByDay() {
    final map = <String, int>{};
    for (final d in widget.history) {
      final prev = map[d.day] ?? 0;
      if (d.steps > prev) map[d.day] = d.steps;
    }
    if (widget.todayDeviceSteps != null) {
      final todayKey = localDateKey(widget.today);
      final prev = map[todayKey] ?? 0;
      if (widget.todayDeviceSteps! > prev) {
        map[todayKey] = widget.todayDeviceSteps!;
      }
    }
    return map;
  }

  DateTime _mondayOf(DateTime d) {
    final clean = localDateOnly(d);
    return clean.subtract(Duration(days: clean.weekday - 1));
  }

  ({
    String rangeLabel,
    List<String> xLabels,
    List<double> values,
    double currentAvg,
    double prevAvg,
    List<int> weekDaysSteps,
  })
  _computeStats(Map<String, int> byDay) {
    final today = localDateOnly(widget.today);
    final weekStart = _mondayOf(today).add(Duration(days: _offset * 7));
    final weekSteps = List<int>.generate(7, (i) {
      final d = weekStart.add(Duration(days: i));
      return byDay[localDateKey(d)] ?? 0;
    });

    if (_range == _StepRange.week) {
      final weekEnd = weekStart.add(const Duration(days: 6));
      final prevStart = weekStart.subtract(const Duration(days: 7));
      final prevSteps = List<int>.generate(7, (i) {
        final d = prevStart.add(Duration(days: i));
        return byDay[localDateKey(d)] ?? 0;
      });
      final curAvg = _avgNonFuture(weekStart, 7, today, byDay);
      final prevAvg = prevSteps.fold(0, (a, b) => a + b) / 7.0;
      return (
        rangeLabel:
            '${DateFormat('dd/MM').format(weekStart)} - ${DateFormat('dd/MM').format(weekEnd)}',
        xLabels: _dayLabels,
        values: weekSteps.map((e) => e.toDouble()).toList(),
        currentAvg: curAvg,
        prevAvg: prevAvg,
        weekDaysSteps: weekSteps,
      );
    }

    if (_range == _StepRange.month) {
      final mDate = DateTime(today.year, today.month + _offset, 1);
      final daysInMonth = DateTime(mDate.year, mDate.month + 1, 0).day;
      final values = <double>[];
      final labels = <String>[];
      var sum = 0;
      var count = 0;
      for (var d = 1; d <= daysInMonth; d++) {
        final dt = DateTime(mDate.year, mDate.month, d);
        final v = byDay[localDateKey(dt)] ?? 0;
        values.add(v.toDouble());
        labels.add(d == 1 || d % 5 == 0 ? '$d' : '');
        if (!dt.isAfter(today)) {
          sum += v;
          count++;
        }
      }
      final prevMonth = DateTime(mDate.year, mDate.month - 1, 1);
      final prevDays = DateTime(prevMonth.year, prevMonth.month + 1, 0).day;
      var prevSum = 0;
      for (var d = 1; d <= prevDays; d++) {
        prevSum += byDay[localDateKey(DateTime(prevMonth.year, prevMonth.month, d))] ?? 0;
      }
      final thisWeekStart = _mondayOf(today);
      final thisWeek = List<int>.generate(
        7,
        (i) => byDay[localDateKey(thisWeekStart.add(Duration(days: i)))] ?? 0,
      );
      return (
        rangeLabel: 'Tháng ${mDate.month}/${mDate.year}',
        xLabels: labels,
        values: values,
        currentAvg: count == 0 ? 0 : sum / count,
        prevAvg: prevDays == 0 ? 0 : prevSum / prevDays,
        weekDaysSteps: thisWeek,
      );
    }

    // 6 Months
    final endMonth = DateTime(today.year, today.month + _offset * 6, 1);
    final startMonth = DateTime(endMonth.year, endMonth.month - 5, 1);
    final values = <double>[];
    final labels = <String>[];
    var totalSum = 0;
    var totalDays = 0;
    for (var i = 0; i < 6; i++) {
      final m = DateTime(startMonth.year, startMonth.month + i, 1);
      final daysInM = DateTime(m.year, m.month + 1, 0).day;
      var mSum = 0;
      var mCount = 0;
      for (var d = 1; d <= daysInM; d++) {
        final dt = DateTime(m.year, m.month, d);
        if (!dt.isAfter(today)) {
          mSum += byDay[localDateKey(dt)] ?? 0;
          mCount++;
        }
      }
      values.add(mCount == 0 ? 0 : mSum / mCount);
      labels.add('T${m.month}');
      totalSum += mSum;
      totalDays += mCount;
    }
    var prevSum = 0;
    var prevDays = 0;
    for (var i = 1; i <= 6; i++) {
      final m = DateTime(startMonth.year, startMonth.month - i, 1);
      final daysInM = DateTime(m.year, m.month + 1, 0).day;
      for (var d = 1; d <= daysInM; d++) {
        prevSum += byDay[localDateKey(DateTime(m.year, m.month, d))] ?? 0;
        prevDays++;
      }
    }
    final thisWeekStart = _mondayOf(today);
    final thisWeek = List<int>.generate(
      7,
      (i) => byDay[localDateKey(thisWeekStart.add(Duration(days: i)))] ?? 0,
    );
    return (
      rangeLabel:
          'T${startMonth.month}/${startMonth.year} - T${endMonth.month}/${endMonth.year}',
      xLabels: labels,
      values: values,
      currentAvg: totalDays == 0 ? 0 : totalSum / totalDays,
      prevAvg: prevDays == 0 ? 0 : prevSum / prevDays,
      weekDaysSteps: thisWeek,
    );
  }

  double _avgNonFuture(
    DateTime start,
    int days,
    DateTime today,
    Map<String, int> byDay,
  ) {
    var sum = 0;
    var count = 0;
    for (var i = 0; i < days; i++) {
      final dt = start.add(Duration(days: i));
      if (!dt.isAfter(today)) {
        sum += byDay[localDateKey(dt)] ?? 0;
        count++;
      }
    }
    return count == 0 ? 0 : sum / count;
  }

  double _niceStep(double maxVal) {
    final target = math.max(300.0, maxVal * 1.15);
    final raw = target / 5.0;
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final norm = raw / mag;
    if (norm <= 1.0) return mag;
    if (norm <= 2.0) return 2.0 * mag;
    if (norm <= 3.0) return 3.0 * mag;
    if (norm <= 5.0) return 5.0 * mag;
    return 10.0 * mag;
  }

  String _formatAxis(double v) {
    if (v <= 0) return '0';
    if (v >= 1000) {
      final k = v / 1000.0;
      final whole = (k - k.roundToDouble()).abs() < 0.01;
      return '${whole ? k.round() : k.toStringAsFixed(1).replaceAll('.', ',')}K';
    }
    return v.round().toString();
  }

  Future<void> _openGoalDialog() async {
    final controller = TextEditingController(text: '$_dailyGoal');
    const presets = [3000, 5000, 8000, 10000, 12500];
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return AlertDialog(
          title: const Text('Điều chỉnh mục tiêu bước chân'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Mục tiêu mỗi ngày (bước)',
                  suffixText: 'bước',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in presets)
                    ActionChip(
                      label: Text(NumberFormat('#,##0', 'vi').format(p)),
                      onPressed: () => controller.text = '$p',
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Gợi ý: 5.000 – 10.000 bước/ngày giúp duy trì vận động tự nhiên tốt.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                final parsed = int.tryParse(
                  controller.text.replaceAll(RegExp(r'[^0-9]'), ''),
                );
                if (parsed != null && parsed >= 1000 && parsed <= 100000) {
                  Navigator.pop(ctx, parsed);
                }
              },
              child: const Text('Lưu'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (result != null) await _saveGoal(result);
  }

  void _openHistorySheet() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final numFmt = NumberFormat('#,##0', 'vi');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: isDark ? const Color(0xFF14161F) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.72,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Text(
                'Nhật ký bước chân',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '30 ngày có dữ liệu gần nhất đã đồng bộ',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              if (widget.history.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text(
                      'Chưa có dữ liệu bước chân đã đồng bộ.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                for (final d in widget.history)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    leading: CircleAvatar(
                      radius: 18,
                      backgroundColor: _green.withValues(alpha: 0.16),
                      child: const Icon(
                        AppIcons.footprints,
                        size: 18,
                        color: _green,
                      ),
                    ),
                    title: Text(
                      d.day,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'Từ ${DateFormat('HH:mm').format(d.startedAt.toLocal())} · khoảng đã đo',
                    ),
                    trailing: Text(
                      '${numFmt.format(d.steps)} bước',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: _green,
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  void _showNeatInfoDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bước chân & mức độ hoạt động'),
        content: const Text(
          'Số bước trung bình mỗi ngày phản ánh mức năng lượng tiêu hao tự nhiên ngoài tập luyện (NEAT). '
          'Duy trì trên 6.500 bước/ngày giúp kiểm soát cân nặng và sức khỏe tim mạch tốt hơn.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đã hiểu'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF151822) : Colors.white;
    final subtleBg = isDark
        ? const Color(0xFF1F2330)
        : const Color(0xFFEDF0F6);
    final borderCol = isDark
        ? const Color(0xFF262B3A)
        : const Color(0xFFE4E7F0);
    final numFmt = NumberFormat('#,##0', 'vi');

    final byDay = _mergedStepsByDay();
    final stats = _computeStats(byDay);
    final maxBar = stats.values.fold(0.0, math.max);
    final interval = _niceStep(math.max(maxBar, stats.currentAvg));
    final maxY = math.max(
      interval * 4,
      ((math.max(maxBar, stats.currentAvg) * 1.12) / interval).ceil() *
          interval,
    );
    final avgRounded = stats.currentAvg.round();
    final prevRounded = stats.prevAvg.round();

    final periodNowLabel = switch (_range) {
      _StepRange.week => 'Trung bình tuần này',
      _StepRange.month => 'Trung bình tháng này',
      _StepRange.sixMonths => 'Trung bình 6 tháng này',
    };
    final periodPrevLabel = switch (_range) {
      _StepRange.week => 'Trung bình tuần trước',
      _StepRange.month => 'Trung bình tháng trước',
      _StepRange.sixMonths => 'Trung bình 6 tháng trước',
    };

    final encouragement = avgRounded >= _dailyGoal
        ? 'Tuyệt vời! Bạn đang duy trì mức bước chân vượt mục tiêu hằng ngày.'
        : avgRounded >= _dailyGoal * 0.6
        ? 'Đang tiến triển tốt! Chỉ thêm một chút nữa là chạm mục tiêu mỗi ngày.'
        : 'Tuần này chưa nhiều bước lắm. Đi bộ một chút hôm nay cũng thành công rồi!';

    const tiers = [
      (
        label: 'ÍT VẬN ĐỘNG',
        range: '< 3.000',
        min: 0,
        max: 2999,
        kind: _ActivityIconKind.sedentary,
        fg: Color(0xFFEF4444),
        bgLight: Color(0xFFFEE2E2),
        bgDark: Color(0xFF3E181C),
      ),
      (
        label: 'NHẸ NHÀNG',
        range: '3.000 - 6.499',
        min: 3000,
        max: 6499,
        kind: _ActivityIconKind.light,
        fg: Color(0xFFF59E0B),
        bgLight: Color(0xFFFEF3C7),
        bgDark: Color(0xFF3A2B12),
      ),
      (
        label: 'TRUNG BÌNH',
        range: '6.500 - 9.999',
        min: 6500,
        max: 9999,
        kind: _ActivityIconKind.moderate,
        fg: Color(0xFF3B82F6),
        bgLight: Color(0xFFDBEAFE),
        bgDark: Color(0xFF142747),
      ),
      (
        label: 'RẤT NĂNG ĐỘNG',
        range: '10.000 - 12.499',
        min: 10000,
        max: 12499,
        kind: _ActivityIconKind.veryActive,
        fg: Color(0xFF22C55E),
        bgLight: Color(0xFFDCFCE7),
        bgDark: Color(0xFF123622),
      ),
      (
        label: 'CỰC KỲ NĂNG ĐỘNG',
        range: '> 12.500',
        min: 12500,
        max: 9999999,
        kind: _ActivityIconKind.extreme,
        fg: Color(0xFF8B5CF6),
        bgLight: Color(0xFFEDE9FE),
        bgDark: Color(0xFF271B4A),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // 1. Segmented period selector: Tuần | Tháng | 6 Tháng
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: subtleBg,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            children: [
              for (final entry in const [
                (_StepRange.week, 'Tuần'),
                (_StepRange.month, 'Tháng'),
                (_StepRange.sixMonths, '6 Tháng'),
              ])
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _range = entry.$1;
                      _offset = 0;
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: _range == entry.$1
                            ? (isDark ? const Color(0xFF393E4F) : Colors.white)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: _range == entry.$1 && !isDark
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.06),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Text(
                        entry.$2,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: _range == entry.$1
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: _range == entry.$1
                              ? theme.colorScheme.onSurface
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Date range switcher: <  23/11 - 29/11  >
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _CircleArrowBtn(
              icon: AppIcons.chevronLeft,
              onTap: () => setState(() => _offset--),
            ),
            Text(
              stats.rangeLabel,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            _CircleArrowBtn(
              icon: AppIcons.chevronRight,
              onTap: _offset < 0 ? () => setState(() => _offset++) : null,
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 3. Bar chart card (clean neutral surface — NO purple background!)
        Container(
          padding: const EdgeInsets.fromLTRB(12, 18, 16, 14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            children: [
              SizedBox(
                height: 215,
                child: BarChart(
                  BarChartData(
                    minY: 0,
                    maxY: maxY,
                    gridData: FlGridData(
                      drawVerticalLine: false,
                      horizontalInterval: interval,
                      getDrawingHorizontalLine: (_) => FlLine(
                        color: theme.colorScheme.outlineVariant.withValues(
                          alpha: isDark ? 0.25 : 0.45,
                        ),
                        strokeWidth: 1,
                        dashArray: [4, 4],
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    extraLinesData: ExtraLinesData(
                      horizontalLines: [
                        if (avgRounded > 0)
                          HorizontalLine(
                            y: stats.currentAvg,
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.85)
                                : const Color(0xFF1E293B),
                            strokeWidth: 1.6,
                            dashArray: [6, 5],
                            label: HorizontalLineLabel(
                              show: true,
                              alignment: Alignment.centerLeft,
                              padding: const EdgeInsets.only(left: 2),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? const Color(0xFF0F172A)
                                    : Colors.white,
                                backgroundColor: isDark
                                    ? Colors.white
                                    : const Color(0xFF1E293B),
                              ),
                              labelResolver: (_) =>
                                  ' ${numFmt.format(avgRounded)} ',
                            ),
                          ),
                      ],
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 44,
                          interval: interval,
                          getTitlesWidget: (v, meta) {
                            final rem = (v / interval).round() * interval - v;
                            if (rem.abs() > interval * 0.02) {
                              return const SizedBox.shrink();
                            }
                            return SideTitleWidget(
                              meta: meta,
                              space: 6,
                              child: Text(
                                _formatAxis(v),
                                maxLines: 1,
                                softWrap: false,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontSize: 10.5,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          getTitlesWidget: (v, meta) {
                            final idx = v.round();
                            if (idx < 0 ||
                                idx >= stats.xLabels.length ||
                                stats.xLabels[idx].isEmpty) {
                              return const SizedBox.shrink();
                            }
                            return SideTitleWidget(
                              meta: meta,
                              child: Text(
                                stats.xLabels[idx],
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: [
                      for (var i = 0; i < stats.values.length; i++)
                        BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: stats.values[i],
                              width: _range == _StepRange.month ? 6 : 18,
                              color: _green,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '- - -',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Bước trung bình',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 24),
                  const Icon(
                    AppIcons.chartColumnIncreasing,
                    size: 16,
                    color: _green,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Dữ liệu ghi nhận',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4. Thống kê bước chân card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: const BoxDecoration(
                      color: _green,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      AppIcons.footprints,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Thống kê bước chân',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: _showNeatInfoDialog,
                              child: Icon(
                                AppIcons.info,
                                size: 17,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Mục tiêu: ${numFmt.format(_dailyGoal)} bước/ngày',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Divider(height: 1, color: borderCol),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: numFmt.format(avgRounded),
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              TextSpan(
                                text: ' bước/ngày',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          periodNowLabel,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: numFmt.format(prevRounded),
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              TextSpan(
                                text: ' bước/ngày',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          periodPrevLabel,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              // 7-day completion row T2 -> CN
              Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            _dayLabels[i],
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: stats.weekDaysSteps[i] >= _dailyGoal
                                  ? _green
                                  : subtleBg,
                            ),
                            child: stats.weekDaysSteps[i] >= _dailyGoal
                                ? const Icon(
                                    AppIcons.checkBold,
                                    size: 16,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              // Encouragement banner (clean blue tint — no purple!)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF10223D)
                      : const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF1E3A5F)
                        : const Color(0xFFBFDBFE),
                  ),
                ),
                child: Text(
                  encouragement,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isDark
                        ? const Color(0xFFDBEAFE)
                        : const Color(0xFF1E3A8A),
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        // 5. Bước chân & mức độ hoạt động (NEAT tiers)
        Row(
          children: [
            Text(
              'Bước chân & mức độ hoạt động',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              onTap: _showNeatInfoDialog,
              child: Icon(
                AppIcons.info,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            children: [
              for (var i = 0; i < tiers.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                Builder(
                  builder: (context) {
                    final t = tiers[i];
                    final isCurrent =
                        avgRounded > 0 &&
                        avgRounded >= t.min &&
                        avgRounded <= t.max;
                    return Container(
                      padding: isCurrent
                          ? const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            )
                          : EdgeInsets.zero,
                      decoration: isCurrent
                          ? BoxDecoration(
                              color: (isDark ? t.bgDark : t.bgLight)
                                  .withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(12),
                            )
                          : null,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isDark ? t.bgDark : t.bgLight,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CustomPaint(
                                    painter: _ActivityLevelIconPainter(
                                      kind: t.kind,
                                      color: t.fg,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  t.label,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: t.fg,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Text(
                            t.range,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '*** Bảng này giúp bạn hiểu bạn đang vận động ở mức nào dựa trên số bước trung bình mỗi ngày từ đó dễ hình dung mức calo tiêu hao tự nhiên (NEAT) của cơ thể.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 18),

        // 6. Action card: Điều chỉnh mục tiêu & Nhật ký bước chân
        Material(
          color: cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: borderCol),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                key: const ValueKey('steps-adjust-goal'),
                onTap: _openGoalDialog,
                title: Text(
                  'Điều chỉnh mục tiêu',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${numFmt.format(_dailyGoal)} bước',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      AppIcons.chevronRight,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: borderCol),
              ListTile(
                key: const ValueKey('steps-open-history'),
                onTap: _openHistorySheet,
                title: Text(
                  'Nhật ký bước chân',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Xem lịch sử',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      AppIcons.chevronRight,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // 7. Device pedometer & Health Connect sync section (preserves all real sync)
        widget.syncSection,
        if (widget.energyCard != null) ...[
          const SizedBox(height: 12),
          widget.energyCard!,
        ],
      ],
    );
  }
}

class _CircleArrowBtn extends StatelessWidget {
  const _CircleArrowBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: isDark ? const Color(0xFF151822) : Colors.white,
      shape: CircleBorder(
        side: BorderSide(
          color: isDark ? const Color(0xFF2B3042) : const Color(0xFFE4E7F0),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(
            icon,
            size: 18,
            color: onTap == null
                ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.35)
                : theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

enum _ActivityIconKind { sedentary, light, moderate, veryActive, extreme }

/// Exact 5 human-silhouette icons matching the Wao activity-level legend:
/// 1. Person sitting on chair
/// 2. Person standing with arms outstretched
/// 3. Person walking
/// 4. Person running
/// 5. Person sprinting with 3 speed lines
class _ActivityLevelIconPainter extends CustomPainter {
  const _ActivityLevelIconPainter({required this.kind, required this.color});

  final _ActivityIconKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.125
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (kind) {
      case _ActivityIconKind.sedentary:
        // Chair backrest + seat + back leg
        final chairPaint = Paint()
          ..color = color.withValues(alpha: 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.085
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(w * 0.25, h * 0.34),
          Offset(w * 0.25, h * 0.88),
          chairPaint,
        );
        canvas.drawLine(
          Offset(w * 0.25, h * 0.66),
          Offset(w * 0.64, h * 0.66),
          chairPaint,
        );
        canvas.drawLine(
          Offset(w * 0.56, h * 0.66),
          Offset(w * 0.56, h * 0.88),
          chairPaint,
        );
        // Person sitting facing right
        canvas.drawCircle(Offset(w * 0.44, h * 0.18), w * 0.10, fill);
        final body = Path()
          ..moveTo(w * 0.42, h * 0.32)
          ..lineTo(w * 0.42, h * 0.56)
          ..lineTo(w * 0.68, h * 0.56)
          ..lineTo(w * 0.72, h * 0.85);
        canvas.drawPath(body, stroke);
        // Arm resting on lap
        canvas.drawLine(
          Offset(w * 0.43, h * 0.38),
          Offset(w * 0.58, h * 0.50),
          stroke..strokeWidth = w * 0.10,
        );

      case _ActivityIconKind.light:
        // Standing person with arms stretched out horizontally
        canvas.drawCircle(Offset(w * 0.50, h * 0.17), w * 0.11, fill);
        // Outstretched arms
        canvas.drawLine(
          Offset(w * 0.14, h * 0.36),
          Offset(w * 0.86, h * 0.36),
          stroke..strokeWidth = w * 0.12,
        );
        // Torso
        canvas.drawLine(
          Offset(w * 0.50, h * 0.36),
          Offset(w * 0.50, h * 0.60),
          stroke..strokeWidth = w * 0.16,
        );
        // Legs slightly apart
        canvas.drawLine(
          Offset(w * 0.47, h * 0.60),
          Offset(w * 0.37, h * 0.89),
          stroke..strokeWidth = w * 0.115,
        );
        canvas.drawLine(
          Offset(w * 0.53, h * 0.60),
          Offset(w * 0.63, h * 0.89),
          stroke..strokeWidth = w * 0.115,
        );

      case _ActivityIconKind.moderate:
        // Walking person facing right
        canvas.drawCircle(Offset(w * 0.55, h * 0.17), w * 0.105, fill);
        // Torso slightly leaning forward
        canvas.drawLine(
          Offset(w * 0.52, h * 0.32),
          Offset(w * 0.47, h * 0.57),
          stroke..strokeWidth = w * 0.14,
        );
        // Front & back arms
        canvas.drawLine(
          Offset(w * 0.52, h * 0.35),
          Offset(w * 0.72, h * 0.49),
          stroke..strokeWidth = w * 0.10,
        );
        canvas.drawLine(
          Offset(w * 0.50, h * 0.35),
          Offset(w * 0.31, h * 0.50),
          stroke..strokeWidth = w * 0.10,
        );
        // Front & back legs striding
        canvas.drawLine(
          Offset(w * 0.48, h * 0.57),
          Offset(w * 0.66, h * 0.88),
          stroke..strokeWidth = w * 0.11,
        );
        canvas.drawLine(
          Offset(w * 0.46, h * 0.57),
          Offset(w * 0.34, h * 0.88),
          stroke..strokeWidth = w * 0.11,
        );

      case _ActivityIconKind.veryActive:
        // Running person facing right (pumping bent arms & bent legs)
        canvas.drawCircle(Offset(w * 0.60, h * 0.17), w * 0.105, fill);
        // Leaning torso
        canvas.drawLine(
          Offset(w * 0.55, h * 0.31),
          Offset(w * 0.45, h * 0.54),
          stroke..strokeWidth = w * 0.135,
        );
        // Front bent arm
        final frontArm = Path()
          ..moveTo(w * 0.55, h * 0.34)
          ..lineTo(w * 0.70, h * 0.44)
          ..lineTo(w * 0.80, h * 0.36);
        canvas.drawPath(frontArm, stroke..strokeWidth = w * 0.10);
        // Back bent arm
        final backArm = Path()
          ..moveTo(w * 0.52, h * 0.34)
          ..lineTo(w * 0.34, h * 0.39)
          ..lineTo(w * 0.25, h * 0.50);
        canvas.drawPath(backArm, stroke..strokeWidth = w * 0.10);
        // Front bent leg
        final frontLeg = Path()
          ..moveTo(w * 0.46, h * 0.54)
          ..lineTo(w * 0.66, h * 0.64)
          ..lineTo(w * 0.60, h * 0.88);
        canvas.drawPath(frontLeg, stroke..strokeWidth = w * 0.11);
        // Back bent leg
        final backLeg = Path()
          ..moveTo(w * 0.44, h * 0.54)
          ..lineTo(w * 0.32, h * 0.72)
          ..lineTo(w * 0.18, h * 0.74);
        canvas.drawPath(backLeg, stroke..strokeWidth = w * 0.11);

      case _ActivityIconKind.extreme:
        // 3 speed lines behind sprinter
        final speedPaint = Paint()
          ..color = color.withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.065
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(w * 0.06, h * 0.34),
          Offset(w * 0.24, h * 0.34),
          speedPaint,
        );
        canvas.drawLine(
          Offset(w * 0.04, h * 0.48),
          Offset(w * 0.20, h * 0.48),
          speedPaint,
        );
        canvas.drawLine(
          Offset(w * 0.08, h * 0.62),
          Offset(w * 0.22, h * 0.62),
          speedPaint,
        );
        // Aggressive forward-leaning sprinter
        canvas.drawCircle(Offset(w * 0.74, h * 0.19), w * 0.10, fill);
        canvas.drawLine(
          Offset(w * 0.64, h * 0.32),
          Offset(w * 0.46, h * 0.54),
          stroke..strokeWidth = w * 0.13,
        );
        final sprintFrontArm = Path()
          ..moveTo(w * 0.62, h * 0.34)
          ..lineTo(w * 0.78, h * 0.40)
          ..lineTo(w * 0.89, h * 0.32);
        canvas.drawPath(sprintFrontArm, stroke..strokeWidth = w * 0.095);
        final sprintBackArm = Path()
          ..moveTo(w * 0.58, h * 0.35)
          ..lineTo(w * 0.40, h * 0.34)
          ..lineTo(w * 0.30, h * 0.44);
        canvas.drawPath(sprintBackArm, stroke..strokeWidth = w * 0.095);
        final sprintFrontLeg = Path()
          ..moveTo(w * 0.47, h * 0.54)
          ..lineTo(w * 0.70, h * 0.60)
          ..lineTo(w * 0.66, h * 0.86);
        canvas.drawPath(sprintFrontLeg, stroke..strokeWidth = w * 0.105);
        final sprintBackLeg = Path()
          ..moveTo(w * 0.45, h * 0.54)
          ..lineTo(w * 0.30, h * 0.72)
          ..lineTo(w * 0.16, h * 0.86);
        canvas.drawPath(sprintBackLeg, stroke..strokeWidth = w * 0.105);
    }
  }

  @override
  bool shouldRepaint(_ActivityLevelIconPainter oldDelegate) =>
      kind != oldDelegate.kind || color != oldDelegate.color;
}
