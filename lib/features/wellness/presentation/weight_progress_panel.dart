import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/utils/local_date_key.dart';
import '../../../shared/providers/local_clock_provider.dart';
import '../../auth/providers/auth_providers.dart';
import '../../profile/models/body_metric.dart';
import '../../profile/providers/profile_providers.dart';
import '../../reports/models/period_report.dart';
import '../../reports/providers/report_providers.dart';

/// Opens the full-screen "Ghi lại cân nặng" screen matching the clean Wao
/// stepper layout on HealthMate's neutral Light/Dark palette.
Future<bool?> openRecordWeightScreen(
  BuildContext context, {
  double? initialWeightKg,
  double? targetWeightKg,
}) {
  return Navigator.of(context, rootNavigator: true).push<bool>(
    MaterialPageRoute<bool>(
      builder: (_) => RecordWeightScreen(
        initialWeightKg: initialWeightKg,
        targetWeightKg: targetWeightKg,
      ),
    ),
  );
}

class _BodyMeasureEntry {
  const _BodyMeasureEntry({required this.value, required this.date});
  final double value;
  final DateTime date;

  Map<String, Object> toJson() => {
    'v': value,
    'd': date.toIso8601String(),
  };

  static _BodyMeasureEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final v = raw['v'];
    final d = raw['d'];
    if (v is! num || d is! String) return null;
    final parsed = DateTime.tryParse(d);
    if (parsed == null) return null;
    return _BodyMeasureEntry(value: v.toDouble(), date: parsed);
  }
}

/// "Chỉ số sức khỏe" screen replacing the old text-heavy WeightProgressPanel.
class WeightProgressPanel extends ConsumerStatefulWidget {
  const WeightProgressPanel({super.key});

  @override
  ConsumerState<WeightProgressPanel> createState() =>
      _WeightProgressPanelState();
}

class _WeightProgressPanelState extends ConsumerState<WeightProgressPanel> {
  List<_BodyMeasureEntry> _bodyFatLogs = const [];
  List<_BodyMeasureEntry> _muscleLogs = const [];

  @override
  void initState() {
    super.initState();
    _loadMeasurements();
  }

  String _prefKey(String metric) {
    final uid = ref.read(authSessionProvider).value?.uid ?? 'guest';
    return 'healthmate_body_${metric}_$uid';
  }

  Future<void> _loadMeasurements() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      List<_BodyMeasureEntry> parse(String key) {
        final raw = prefs.getString(key);
        if (raw == null || raw.isEmpty) return const [];
        final list = jsonDecode(raw);
        if (list is! List) return const [];
        return list
            .map(_BodyMeasureEntry.fromJson)
            .whereType<_BodyMeasureEntry>()
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
      }

      if (!mounted) return;
      setState(() {
        _bodyFatLogs = parse(_prefKey('fat'));
        _muscleLogs = parse(_prefKey('muscle'));
      });
    } catch (_) {}
  }

  Future<void> _addMeasurement({
    required String metricKey,
    required String title,
    required String unit,
    required double min,
    required double max,
  }) async {
    final ctrl = TextEditingController();
    final val = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Ghi $title'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: '$title ($unit)',
            suffixText: unit,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = double.tryParse(
                ctrl.text.trim().replaceAll(',', '.'),
              );
              if (parsed != null && parsed >= min && parsed <= max) {
                Navigator.pop(ctx, parsed);
              }
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (val == null || !mounted) return;

    final now = ref.read(currentLocalTimeProvider)();
    final entry = _BodyMeasureEntry(value: val, date: now);
    final updated = [
      ...(metricKey == 'fat' ? _bodyFatLogs : _muscleLogs),
      entry,
    ];
    setState(() {
      if (metricKey == 'fat') {
        _bodyFatLogs = updated;
      } else {
        _muscleLogs = updated;
      }
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefKey(metricKey),
        jsonEncode(updated.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF151822) : Colors.white;
    final subBg = isDark ? const Color(0xFF1F2330) : const Color(0xFFEDF0F6);
    final borderCol = isDark
        ? const Color(0xFF262B3A)
        : const Color(0xFFE4E7F0);
    final accent = isDark ? const Color(0xFF8B5CF6) : const Color(0xFF6D28D9);
    final decFmt = NumberFormat('0.#', 'vi');
    final dateFmt = DateFormat('dd/MM/yyyy');

    final today = localDateOnly(ref.watch(localClockProvider));
    final profile = ref.watch(userProfileProvider).value;
    final range = ReportRange(
      DateTime(today.year, today.month, today.day + 1),
      90,
    );
    final metricsAsync = ref.watch(periodMetricsProvider(range));
    final latestAsync = ref.watch(latestBodyMetricProvider(today));
    final latestMetric = latestAsync.value?.firstOrNull;
    final allMetrics = metricsAsync.value ?? const <BodyMetric>[];
    final targetWeight = profile?.targetWeightKg;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // 1. Cân nặng gần nhất card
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
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5B83D),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      AppIcons.scale,
                      size: 16,
                      color: Color(0xFF2B1C00),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Cân nặng gần nhất',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          latestMetric == null
                              ? '— kg'
                              : '${decFmt.format(latestMetric.weightKg)} kg',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: accent,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          latestMetric == null
                              ? 'Chưa ghi nhận'
                              : dateFmt.format(latestMetric.measuredAt),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    key: const ValueKey('health-update-weight-btn'),
                    onPressed: () async {
                      final saved = await openRecordWeightScreen(
                        context,
                        initialWeightKg:
                            latestMetric?.weightKg ?? targetWeight ?? 60.0,
                        targetWeightKg: targetWeight,
                      );
                      if (saved == true && mounted) {
                        ref.invalidate(latestBodyMetricProvider(today));
                        ref.invalidate(periodMetricsProvider(range));
                      }
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: const Text(
                      'Cập nhật',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 126,
                child: _WeightGridChart(
                  metrics: allMetrics,
                  latestFallback: latestMetric,
                  targetWeight: targetWeight,
                  accent: accent,
                  isDark: isDark,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        // 2. Section: Chỉ số sức khỏe và đo lường
        Text(
          'Chỉ số sức khỏe và đo lường',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        const SizedBox(height: 12),

        // Tỷ lệ mỡ card
        _BodyMeasurementCard(
          key: const ValueKey('health-body-fat-card'),
          title: 'Tỷ lệ mỡ',
          unit: '%',
          entries: _bodyFatLogs,
          cardBg: cardBg,
          subBg: subBg,
          borderCol: borderCol,
          accent: accent,
          onAdd: () => _addMeasurement(
            metricKey: 'fat',
            title: 'Tỷ lệ mỡ',
            unit: '%',
            min: 3,
            max: 70,
          ),
        ),
        const SizedBox(height: 12),

        // Khối lượng cơ card
        _BodyMeasurementCard(
          key: const ValueKey('health-muscle-mass-card'),
          title: 'Khối lượng cơ',
          unit: 'kg',
          entries: _muscleLogs,
          cardBg: cardBg,
          subBg: subBg,
          borderCol: borderCol,
          accent: accent,
          onAdd: () => _addMeasurement(
            metricKey: 'muscle',
            title: 'Khối lượng cơ',
            unit: 'kg',
            min: 10,
            max: 150,
          ),
        ),
      ],
    );
  }
}

class _WeightGridChart extends StatelessWidget {
  const _WeightGridChart({
    required this.metrics,
    required this.latestFallback,
    required this.targetWeight,
    required this.accent,
    required this.isDark,
  });

  final List<BodyMetric> metrics;
  final BodyMetric? latestFallback;
  final double? targetWeight;
  final Color accent;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ordered = [...metrics]
      ..sort((a, b) => a.measuredAt.compareTo(b.measuredAt));
    final points = ordered.isNotEmpty
        ? ordered
        : (latestFallback != null ? [latestFallback!] : const <BodyMetric>[]);

    final allY = <double>[
      for (final p in points) p.weightKg,
      ?targetWeight,
    ];
    final minVal = allY.isEmpty ? 50.0 : allY.reduce(math.min);
    final maxVal = allY.isEmpty ? 70.0 : allY.reduce(math.max);
    final span = math.max(4.0, (maxVal - minVal) * 1.4);
    final minY = (minVal - span * 0.25).floorToDouble();
    final maxY = (maxVal + span * 0.25).ceilToDouble();

    final spots = <FlSpot>[
      if (points.length == 1) ...[
        FlSpot(0, points.first.weightKg),
        FlSpot(1, points.first.weightKg),
      ] else
        for (var i = 0; i < points.length; i++)
          FlSpot(i.toDouble(), points[i].weightKg),
    ];

    final gridColor = theme.colorScheme.outlineVariant.withValues(
      alpha: isDark ? 0.28 : 0.45,
    );
    final lineColor = isDark ? Colors.white : const Color(0xFF1E293B);

    return Row(
      children: [
        if (targetWeight != null)
          Padding(
            padding: const EdgeInsets.only(right: 8, bottom: 32),
            child: Text(
              NumberFormat('0.#', 'vi').format(targetWeight!),
              style: theme.textTheme.labelSmall?.copyWith(
                color: accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        Expanded(
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: math.max(1, spots.length - 1).toDouble(),
              minY: minY,
              maxY: maxY,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: true,
                drawHorizontalLine: true,
                horizontalInterval: math.max(1, (maxY - minY) / 4),
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: gridColor, strokeWidth: 1),
                getDrawingVerticalLine: (_) =>
                    FlLine(color: gridColor, strokeWidth: 1),
              ),
              borderData: FlBorderData(
                show: true,
                border: Border.all(color: gridColor),
              ),
              titlesData: const FlTitlesData(
                topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
              ),
              extraLinesData: ExtraLinesData(
                horizontalLines: [
                  if (targetWeight != null)
                    HorizontalLine(
                      y: targetWeight!,
                      color: lineColor.withValues(alpha: 0.78),
                      strokeWidth: 2,
                    ),
                ],
              ),
              lineBarsData: [
                if (spots.isNotEmpty)
                  LineChartBarData(
                    spots: spots,
                    color: lineColor,
                    barWidth: 2.2,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                        radius: 4.5,
                        color: isDark ? const Color(0xFF151822) : Colors.white,
                        strokeWidth: 2.2,
                        strokeColor: lineColor,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BodyMeasurementCard extends StatelessWidget {
  const _BodyMeasurementCard({
    required this.title,
    required this.unit,
    required this.entries,
    required this.cardBg,
    required this.subBg,
    required this.borderCol,
    required this.accent,
    required this.onAdd,
    super.key,
  });

  final String title;
  final String unit;
  final List<_BodyMeasureEntry> entries;
  final Color cardBg;
  final Color subBg;
  final Color borderCol;
  final Color accent;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final latest = entries.isEmpty ? null : entries.last;
    final decFmt = NumberFormat('0.#', 'vi');
    final dateFmt = DateFormat('dd/MM/yyyy');

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Material(
                color: subBg,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onAdd,
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(AppIcons.plus, size: 18, color: accent),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 112,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      latest == null
                          ? '- $unit'
                          : '${decFmt.format(latest.value)} $unit',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Cập nhật: ${latest == null ? '–' : dateFmt.format(latest.date)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 76,
                  child: entries.isEmpty
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (var i = 0; i < 3; i++)
                              Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      height: 1,
                                      color: theme.colorScheme.outlineVariant
                                          .withValues(
                                            alpha: isDark ? 0.35 : 0.6,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '-',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        )
                      : LineChart(
                          LineChartData(
                            minX: 0,
                            maxX: math.max(1, entries.length - 1).toDouble(),
                            gridData: FlGridData(
                              drawVerticalLine: false,
                              getDrawingHorizontalLine: (_) => FlLine(
                                color: theme.colorScheme.outlineVariant
                                    .withValues(alpha: 0.35),
                                strokeWidth: 1,
                                dashArray: [4, 4],
                              ),
                            ),
                            borderData: FlBorderData(show: false),
                            titlesData: const FlTitlesData(
                              topTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                            ),
                            lineBarsData: [
                              LineChartBarData(
                                spots: [
                                  if (entries.length == 1) ...[
                                    FlSpot(0, entries.first.value),
                                    FlSpot(1, entries.first.value),
                                  ] else
                                    for (var i = 0; i < entries.length; i++)
                                      FlSpot(i.toDouble(), entries[i].value),
                                ],
                                color: accent,
                                barWidth: 2.2,
                                isStrokeCapRound: true,
                                dotData: const FlDotData(show: true),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Full-screen "Ghi lại cân nặng" matching Image 9 on clean Light/Dark canvas.
class RecordWeightScreen extends ConsumerStatefulWidget {
  const RecordWeightScreen({
    this.initialWeightKg,
    this.targetWeightKg,
    super.key,
  });

  final double? initialWeightKg;
  final double? targetWeightKg;

  @override
  ConsumerState<RecordWeightScreen> createState() => _RecordWeightScreenState();
}

class _RecordWeightScreenState extends ConsumerState<RecordWeightScreen> {
  late double _weightKg;
  late DateTime _measuredAt;
  Uint8List? _photoBytes;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _weightKg = ((widget.initialWeightKg ?? 60.0) * 10).round() / 10.0;
    _measuredAt = DateTime.now();
  }

  void _stepWeight(double delta) {
    setState(() {
      _weightKg = ((_weightKg + delta).clamp(20.0, 300.0) * 10).round() / 10.0;
    });
  }

  Future<void> _editWeightDirectly() async {
    final ctrl = TextEditingController(
      text: _weightKg.toStringAsFixed(1).replaceAll('.', ','),
    );
    final entered = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nhập cân nặng'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(suffixText: 'kg'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(ctrl.text.trim().replaceAll(',', '.'));
              if (v != null && v >= 20 && v <= 300) {
                Navigator.pop(ctx, (v * 10).round() / 10.0);
              }
            },
            child: const Text('Xong'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (entered != null && mounted) setState(() => _weightKg = entered);
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(AppIcons.image),
              title: const Text('Chọn từ thư viện ảnh'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(AppIcons.camera),
              title: const Text('Chụp ảnh mới'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 720,
        imageQuality: 80,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (mounted) setState(() => _photoBytes = bytes);
    } catch (_) {}
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _measuredAt.isAfter(today) ? today : _measuredAt,
      firstDate: DateTime(2020),
      lastDate: today,
    );
    if (picked != null && mounted) {
      setState(() {
        _measuredAt = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _measuredAt.hour,
          _measuredAt.minute,
        );
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final ok = await ref
          .read(profileControllerProvider.notifier)
          .addBodyMetric(
            BodyMetricDraft(
              weightKg: _weightKg,
              measuredAt: _measuredAt,
              note: '',
            ),
          );
      if (!mounted) return;
      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã lưu cân nặng ${NumberFormat('0.#', 'vi').format(_weightKg)} kg.',
            ),
          ),
        );
        Navigator.of(context).pop(true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Chưa lưu được cân nặng. Vui lòng thử lại.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final canvasBg = isDark ? const Color(0xFF08090D) : const Color(0xFFF4F6FA);
    final cardBg = isDark ? const Color(0xFF151822) : Colors.white;
    final subBg = isDark ? const Color(0xFF1F2330) : const Color(0xFFE9ECF4);
    final borderCol = isDark
        ? const Color(0xFF282D3D)
        : const Color(0xFFE2E6F0);
    final accent = isDark ? const Color(0xFF8B5CF6) : const Color(0xFF6D28D9);
    final decFmt = NumberFormat('0.0', 'vi');
    final targetFmt = NumberFormat('0.#', 'vi');

    return Scaffold(
      backgroundColor: canvasBg,
      appBar: AppBar(
        backgroundColor: canvasBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: true,
        title: const Text(
          'Ghi lại cân nặng',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: 'Đóng',
            icon: const Icon(AppIcons.x),
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              children: [
                // Photo picker box
                Center(
                  child: GestureDetector(
                    onTap: _pickPhoto,
                    child: Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: borderCol),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _photoBytes != null
                          ? Image.memory(_photoBytes!, fit: BoxFit.cover)
                          : Icon(
                              AppIcons.image,
                              size: 52,
                              color: theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.55),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: TextButton.icon(
                    onPressed: _pickPhoto,
                    icon: Icon(AppIcons.plus, size: 17, color: accent),
                    label: Text(
                      'Thêm ảnh chụp',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                // Current weight title + target subtitle
                Text(
                  'Cân nặng hiện tại',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (widget.targetWeightKg != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Mục tiêu: ${targetFmt.format(widget.targetWeightKg!)} kg',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                // -  55,6 Kg  +
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _StepCircleBtn(
                      key: const ValueKey('weight-minus-btn'),
                      icon: AppIcons.circleMinus,
                      bg: subBg,
                      onTap: () => _stepWeight(-0.1),
                    ),
                    const SizedBox(width: 24),
                    GestureDetector(
                      onTap: _editWeightDirectly,
                      child: Text(
                        '${decFmt.format(_weightKg)} Kg',
                        key: const ValueKey('weight-value-text'),
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),
                    _StepCircleBtn(
                      key: const ValueKey('weight-plus-btn'),
                      icon: AppIcons.plus,
                      bg: subBg,
                      onTap: () => _stepWeight(0.1),
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                // Ngày cân row
                Material(
                  color: cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: borderCol),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _pickDate,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 15,
                      ),
                      child: Row(
                        children: [
                          Text(
                            'Ngày cân',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            DateFormat('dd/MM/yyyy').format(_measuredAt),
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(
                            AppIcons.calendar,
                            size: 20,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Bottom CTA
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  key: const ValueKey('record-weight-save-btn'),
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: Text(
                    _saving ? 'Đang lưu...' : 'Lưu cân nặng',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepCircleBtn extends StatelessWidget {
  const _StepCircleBtn({
    required this.icon,
    required this.bg,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final Color bg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 20)),
      ),
    );
  }
}

/// Computes weekly weight averages where each measured day carries equal weight.
Map<String, double> weeklyWeightAverages(List<BodyMetric> metrics) {
  final byDay = <String, List<double>>{};
  for (final m in metrics) {
    final key = localDateKey(m.measuredAt.toLocal());
    (byDay[key] ??= []).add(m.weightKg);
  }
  final byWeek = <String, List<double>>{};
  for (final e in byDay.entries) {
    final day = DateTime.parse(e.key);
    final monday = localDateOnly(day).subtract(Duration(days: day.weekday - 1));
    final weekKey = localDateKey(monday);
    final dayAvg = e.value.reduce((a, b) => a + b) / e.value.length;
    (byWeek[weekKey] ??= []).add(dayAvg);
  }
  final keys = byWeek.keys.toList()..sort();
  return {
    for (final k in keys)
      k: byWeek[k]!.reduce((a, b) => a + b) / byWeek[k]!.length,
  };
}
