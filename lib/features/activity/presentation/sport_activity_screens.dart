import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_icons.dart';
import '../../profile/providers/profile_providers.dart';
import '../../wellness/providers/wellness_providers.dart';
import '../models/activity_log.dart';
import '../providers/activity_providers.dart';

class SportIntensityOption {
  const SportIntensityOption({required this.label, required this.met});
  final String label;
  final double met;
}

class SportCatalogItem {
  const SportCatalogItem({
    required this.id,
    required this.title,
    required this.activityType,
    required this.defaultMet,
    required this.imageUrl,
    required this.accentColor,
    required this.icon,
    this.tracksDistance = false,
    this.intensities = const [],
  });

  final String id;
  final String title;
  final ActivityType activityType;
  final double defaultMet;
  final String imageUrl;
  final Color accentColor;
  final IconData icon;
  final bool tracksDistance;
  final List<SportIntensityOption> intensities;
}

const kQuickSportCatalog = <SportCatalogItem>[
  SportCatalogItem(
    id: 'running',
    title: 'Chạy nhanh (Running)',
    activityType: ActivityType.running,
    defaultMet: 8.3,
    tracksDistance: true,
    accentColor: Color(0xFFEF4444),
    icon: Icons.directions_run_rounded,
    imageUrl:
        'https://images.unsplash.com/photo-1552674605-db6ffd4facb5?auto=format&fit=crop&w=700&q=80',
  ),
  SportCatalogItem(
    id: 'cycling',
    title: 'Đạp xe (Cycling)',
    activityType: ActivityType.cycling,
    defaultMet: 6.8,
    tracksDistance: true,
    accentColor: Color(0xFF10B981),
    icon: Icons.directions_bike_rounded,
    imageUrl:
        'https://images.unsplash.com/photo-1541625602330-2277a4c46182?auto=format&fit=crop&w=700&q=80',
  ),
  SportCatalogItem(
    id: 'badminton',
    title: 'Cầu lông (Badminton)',
    activityType: ActivityType.other,
    defaultMet: 5.5,
    accentColor: Color(0xFF06B6D4),
    icon: Icons.sports_tennis_rounded,
    imageUrl:
        'https://images.unsplash.com/photo-1626224583764-f87db24ac4ea?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Nghiệp dư', met: 5.5),
      SportIntensityOption(label: 'Trung bình', met: 6.5),
      SportIntensityOption(label: 'Thi đấu', met: 7.5),
    ],
  ),
  SportCatalogItem(
    id: 'pickleball',
    title: 'Pickleball',
    activityType: ActivityType.other,
    defaultMet: 5.2,
    accentColor: Color(0xFF8B5CF6),
    icon: Icons.sports_baseball_rounded,
    imageUrl:
        'https://images.unsplash.com/photo-1686744181271-547f97c83f5b?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Nghiệp dư', met: 4.8),
      SportIntensityOption(label: 'Trung bình', met: 5.8),
      SportIntensityOption(label: 'Thi đấu', met: 6.8),
    ],
  ),
  SportCatalogItem(
    id: 'yoga',
    title: 'Yoga',
    activityType: ActivityType.yoga,
    defaultMet: 3.0,
    accentColor: Color(0xFFA855F7),
    icon: Icons.self_improvement_rounded,
    imageUrl:
        'https://images.unsplash.com/photo-1544367567-0f2fcb009e0b?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Nadisodhana yoga', met: 2.3),
      SportIntensityOption(label: 'Hatha yoga', met: 2.8),
      SportIntensityOption(label: 'Vinyasa yoga', met: 3.8),
      SportIntensityOption(label: 'Power yoga', met: 4.5),
    ],
  ),
  SportCatalogItem(
    id: 'walking',
    title: 'Đi bộ (Walking)',
    activityType: ActivityType.walking,
    defaultMet: 3.8,
    tracksDistance: true,
    accentColor: Color(0xFF0EA5E9),
    icon: Icons.directions_walk_rounded,
    imageUrl:
        'https://images.unsplash.com/photo-1502224562085-639556652f33?auto=format&fit=crop&w=700&q=80',
  ),
  SportCatalogItem(
    id: 'strength',
    title: 'Gym / Tạ (Weight Training)',
    activityType: ActivityType.strength,
    defaultMet: 5.0,
    accentColor: Color(0xFF6366F1),
    icon: Icons.fitness_center_rounded,
    imageUrl:
        'https://images.unsplash.com/photo-1534438327276-14e5300c3a48?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Nhẹ', met: 3.5),
      SportIntensityOption(label: 'Trung bình', met: 5.0),
      SportIntensityOption(label: 'Nặng', met: 6.5),
    ],
  ),
];

const kAllSportsCatalog = <SportCatalogItem>[
  ...kQuickSportCatalog,
  SportCatalogItem(
    id: 'aerobics',
    title: 'Aerobic / Nhảy nhịp điệu',
    activityType: ActivityType.other,
    defaultMet: 6.5,
    accentColor: Color(0xFFEC4899),
    icon: AppIcons.activity,
    imageUrl:
        'https://images.unsplash.com/photo-1518611012118-696072aa579a?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Nhẹ', met: 5.0),
      SportIntensityOption(label: 'Trung bình', met: 6.5),
      SportIntensityOption(label: 'Cao', met: 7.8),
    ],
  ),
  SportCatalogItem(
    id: 'bowling',
    title: 'Bowling',
    activityType: ActivityType.other,
    defaultMet: 3.0,
    accentColor: Color(0xFF3B82F6),
    icon: AppIcons.activity,
    imageUrl:
        'https://images.unsplash.com/photo-1538511059256-46e76f17f70b?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Giải trí', met: 3.0),
      SportIntensityOption(label: 'Thi đấu', met: 3.8),
    ],
  ),
  SportCatalogItem(
    id: 'futsal',
    title: 'Bóng đá trong nhà (Futsal)',
    activityType: ActivityType.other,
    defaultMet: 8.0,
    accentColor: Color(0xFF22C55E),
    icon: AppIcons.activity,
    imageUrl:
        'https://images.unsplash.com/photo-1574629810360-7efbbe195018?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Nghiệp dư', met: 7.0),
      SportIntensityOption(label: 'Thi đấu', met: 9.0),
    ],
  ),
  SportCatalogItem(
    id: 'calisthenics',
    title: 'Bài tập thể chất (Calisthenics)',
    activityType: ActivityType.strength,
    defaultMet: 4.5,
    accentColor: Color(0xFF8B5CF6),
    icon: AppIcons.dumbbell,
    imageUrl:
        'https://images.unsplash.com/photo-1571019614242-c5c5dee9f50b?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Cơ bản', met: 3.8),
      SportIntensityOption(label: 'Trung bình', met: 4.8),
      SportIntensityOption(label: 'Nâng cao', met: 7.5),
    ],
  ),
  SportCatalogItem(
    id: 'baseball',
    title: 'Bóng chày (Baseball)',
    activityType: ActivityType.other,
    defaultMet: 5.0,
    accentColor: Color(0xFFF59E0B),
    icon: AppIcons.activity,
    imageUrl:
        'https://images.unsplash.com/photo-1508344928928-7165b67de128?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Nghiệp dư', met: 4.5),
      SportIntensityOption(label: 'Thi đấu', met: 6.0),
    ],
  ),
  SportCatalogItem(
    id: 'aussie_football',
    title: 'Bóng bầu dục Úc (Australian Football)',
    activityType: ActivityType.other,
    defaultMet: 8.0,
    accentColor: Color(0xFFEF4444),
    icon: AppIcons.activity,
    imageUrl:
        'https://images.unsplash.com/photo-1508098682722-e99c43a406b2?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Tập luyện', met: 6.5),
      SportIntensityOption(label: 'Thi đấu', met: 8.5),
    ],
  ),
  SportCatalogItem(
    id: 'handball',
    title: 'Bóng ném (Handball)',
    activityType: ActivityType.other,
    defaultMet: 8.0,
    accentColor: Color(0xFF0EA5E9),
    icon: AppIcons.activity,
    imageUrl:
        'https://images.unsplash.com/photo-1519861531473-9200262188bf?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Nghiệp dư', met: 7.0),
      SportIntensityOption(label: 'Thi đấu', met: 9.5),
    ],
  ),
  SportCatalogItem(
    id: 'basketball',
    title: 'Bóng rổ (Basketball)',
    activityType: ActivityType.other,
    defaultMet: 6.5,
    accentColor: Color(0xFFF97316),
    icon: AppIcons.activity,
    imageUrl:
        'https://images.unsplash.com/photo-1546519638-68e109498ffc?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Ném rổ nhẹ', met: 4.5),
      SportIntensityOption(label: 'Đấu nửa sân', met: 6.5),
      SportIntensityOption(label: 'Thi đấu toàn sân', met: 8.0),
    ],
  ),
  SportCatalogItem(
    id: 'swimming',
    title: 'Bơi lội (Swimming)',
    activityType: ActivityType.other,
    defaultMet: 6.0,
    tracksDistance: true,
    accentColor: Color(0xFF06B6D4),
    icon: AppIcons.droplet,
    imageUrl:
        'https://images.unsplash.com/photo-1530549387789-4c1017266635?auto=format&fit=crop&w=700&q=80',
  ),
  SportCatalogItem(
    id: 'volleyball',
    title: 'Bóng chuyền (Volleyball)',
    activityType: ActivityType.other,
    defaultMet: 4.5,
    accentColor: Color(0xFFEAB308),
    icon: AppIcons.activity,
    imageUrl:
        'https://images.unsplash.com/photo-1612872087720-bb876e2e67d1?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Nghiệp dư', met: 4.0),
      SportIntensityOption(label: 'Thi đấu', met: 6.0),
    ],
  ),
  SportCatalogItem(
    id: 'table_tennis',
    title: 'Bóng bàn (Table Tennis)',
    activityType: ActivityType.other,
    defaultMet: 4.0,
    accentColor: Color(0xFFEF4444),
    icon: AppIcons.activity,
    imageUrl:
        'https://images.unsplash.com/photo-1534158914592-062992fbe900?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Nghiệp dư', met: 4.0),
      SportIntensityOption(label: 'Thi đấu', met: 5.5),
    ],
  ),
  SportCatalogItem(
    id: 'hiking',
    title: 'Leo núi / Trekking (Hiking)',
    activityType: ActivityType.walking,
    defaultMet: 6.0,
    tracksDistance: true,
    accentColor: Color(0xFF16A34A),
    icon: AppIcons.footprints,
    imageUrl:
        'https://images.unsplash.com/photo-1551632811-561732d1e306?auto=format&fit=crop&w=700&q=80',
  ),
  SportCatalogItem(
    id: 'jump_rope',
    title: 'Nhảy dây (Jump Rope)',
    activityType: ActivityType.other,
    defaultMet: 9.8,
    accentColor: Color(0xFFF43F5E),
    icon: AppIcons.flameFill,
    imageUrl:
        'https://images.unsplash.com/photo-1517836357463-d25dfeac3438?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Chậm', met: 8.8),
      SportIntensityOption(label: 'Trung bình', met: 11.8),
      SportIntensityOption(label: 'Nhanh', met: 12.3),
    ],
  ),
  SportCatalogItem(
    id: 'pilates',
    title: 'Pilates',
    activityType: ActivityType.yoga,
    defaultMet: 3.0,
    accentColor: Color(0xFFC084FC),
    icon: AppIcons.leaf,
    imageUrl:
        'https://images.unsplash.com/photo-1518611012118-696072aa579a?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Cơ bản', met: 3.0),
      SportIntensityOption(label: 'Reformer', met: 4.0),
    ],
  ),
  SportCatalogItem(
    id: 'tennis',
    title: 'Quần vợt (Tennis)',
    activityType: ActivityType.other,
    defaultMet: 7.3,
    accentColor: Color(0xFF84CC16),
    icon: AppIcons.workout,
    imageUrl:
        'https://images.unsplash.com/photo-1595435934249-5df7ed86e1c0?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Đánh đôi', met: 6.0),
      SportIntensityOption(label: 'Đánh đơn', met: 8.0),
    ],
  ),
  SportCatalogItem(
    id: 'martial_arts',
    title: 'Võ thuật / Boxing',
    activityType: ActivityType.other,
    defaultMet: 7.8,
    accentColor: Color(0xFFDC2626),
    icon: AppIcons.flameFill,
    imageUrl:
        'https://images.unsplash.com/photo-1549719386-74dfcbf7dbed?auto=format&fit=crop&w=700&q=80',
    intensities: [
      SportIntensityOption(label: 'Đánh bao cát', met: 5.5),
      SportIntensityOption(label: 'Đối kháng', met: 9.0),
    ],
  ),
];

/// Wao-style sport detail logger matching Images 3–7:
/// - AppBar: `<` | Sport Title | `Lưu`
/// - Centered rounded sport photo banner
/// - Distance (Km) OR Mức độ picker + Thời gian (Phút) + Calo tiêu thụ (kcal)
class SportActivityLogScreen extends ConsumerStatefulWidget {
  const SportActivityLogScreen({
    required this.sport,
    required this.selectedDate,
    super.key,
  });

  final SportCatalogItem sport;
  final DateTime selectedDate;

  @override
  ConsumerState<SportActivityLogScreen> createState() =>
      _SportActivityLogScreenState();
}

class _SportActivityLogScreenState
    extends ConsumerState<SportActivityLogScreen> {
  final _distanceCtrl = TextEditingController(text: '0');
  final _minutesCtrl = TextEditingController(text: '0');
  late SportIntensityOption? _selectedIntensity;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedIntensity = widget.sport.intensities.isNotEmpty
        ? widget.sport.intensities.first
        : null;
    _minutesCtrl.addListener(() => setState(() {}));
    _distanceCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _distanceCtrl.dispose();
    _minutesCtrl.dispose();
    super.dispose();
  }

  double get _met => _selectedIntensity?.met ?? widget.sport.defaultMet;

  int get _minutes => int.tryParse(_minutesCtrl.text.trim()) ?? 0;

  double get _distanceKm =>
      double.tryParse(_distanceCtrl.text.trim().replaceAll(',', '.')) ?? 0;

  double get _weightKg =>
      ref.watch(latestBodyMetricProvider(widget.selectedDate)).value?.firstOrNull?.weightKg ??
      60.0;

  double get _estimatedKcal {
    if (_minutes <= 0) return 0;
    // Active kcal estimate using net MET = max(1, MET - 1) * kg * hours
    final activeMet = (_met - 1.0).clamp(1.0, 20.0);
    return activeMet * _weightKg * (_minutes / 60.0);
  }

  Future<void> _pickIntensity() async {
    final options = widget.sport.intensities;
    if (options.isEmpty) return;
    final chosen = await showModalBottomSheet<SportIntensityOption>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final opt in options)
              ListTile(
                title: Text(opt.label),
                subtitle: Text('${opt.met.toStringAsFixed(1)} MET'),
                trailing: opt.label == _selectedIntensity?.label
                    ? const Icon(AppIcons.check)
                    : null,
                onTap: () => Navigator.pop(ctx, opt),
              ),
          ],
        ),
      ),
    );
    if (chosen != null && mounted) {
      setState(() => _selectedIntensity = chosen);
    }
  }

  Future<void> _save() async {
    if (_saving || _minutes <= 0) return;
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final performedAt = DateTime(
        widget.selectedDate.year,
        widget.selectedDate.month,
        widget.selectedDate.day,
        now.hour,
        now.minute,
      );
      final kcal = _estimatedKcal;
      final parts = <String>[widget.sport.title];
      if (_selectedIntensity != null) parts.add(_selectedIntensity!.label);
      if (widget.sport.tracksDistance && _distanceKm > 0) {
        parts.add('${_distanceKm.toStringAsFixed(1)} km');
      }
      final draft = ActivityLogDraft(
        type: widget.sport.activityType,
        durationMinutes: _minutes,
        performedAt: performedAt,
        note: parts.join(' · '),
        caloriesBurned: kcal > 0 ? double.parse(kcal.toStringAsFixed(1)) : null,
      );
      final ok = await ref.read(activityControllerProvider.notifier).add(draft);
      if (!mounted) return;
      if (ok) {
        Navigator.pop(context, true);
      } else {
        setState(() => _saving = false);
      }
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF100F18) : const Color(0xFFF6F6FA);
    final titleInk = isDark ? Colors.white : const Color(0xFF111318);
    final mutedInk = isDark ? Colors.white54 : const Color(0xFF64748B);
    final dividerCol = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.10);
    final canSave = _minutes > 0 && !_saving;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(AppIcons.chevronLeft),
          onPressed: () => Navigator.pop(context),
        ),
        centerTitle: true,
        title: Text(
          widget.sport.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: titleInk,
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('sport-save-btn'),
            onPressed: canSave ? _save : null,
            child: Text(
              _saving ? 'Đang lưu...' : 'Lưu',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: canSave
                    ? (isDark
                          ? const Color(0xFF9C72FF)
                          : const Color(0xFF7C4DFF))
                    : mutedInk,
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Center(
            child: Container(
              width: 220,
              height: 140,
              decoration: BoxDecoration(
                color: widget.sport.accentColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(18),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.network(
                widget.sport.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Center(
                  child: Icon(
                    widget.sport.icon,
                    size: 48,
                    color: widget.sport.accentColor,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),
          if (widget.sport.tracksDistance) ...[
            _SportNumericRow(
              label: 'Khoảng cách',
              unit: 'Km',
              controller: _distanceCtrl,
              decimal: true,
              titleInk: titleInk,
              mutedInk: mutedInk,
            ),
            Divider(color: dividerCol, height: 1),
          ] else if (_selectedIntensity != null) ...[
            InkWell(
              onTap: _pickIntensity,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  children: [
                    Text(
                      'Mức độ',
                      style: TextStyle(fontSize: 16, color: mutedInk),
                    ),
                    const Spacer(),
                    Text(
                      _selectedIntensity!.label,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: titleInk,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(AppIcons.chevronRight, size: 18, color: titleInk),
                  ],
                ),
              ),
            ),
            Divider(color: dividerCol, height: 1),
          ],
          _SportNumericRow(
            key: const ValueKey('sport-minutes-row'),
            label: 'Thời gian',
            unit: 'Phút',
            controller: _minutesCtrl,
            decimal: false,
            titleInk: titleInk,
            mutedInk: mutedInk,
          ),
          Divider(color: dividerCol, height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Row(
              children: [
                Text(
                  'Calo tiêu thụ',
                  style: TextStyle(fontSize: 16, color: mutedInk),
                ),
                const Spacer(),
                Text(
                  _minutes > 0
                      ? '${_estimatedKcal.round()} kcal'
                      : 'kcal',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _minutes > 0 ? titleInk : mutedInk,
                  ),
                ),
              ],
            ),
          ),
          Divider(color: dividerCol, height: 1),
        ],
      ),
    );
  }
}

class _SportNumericRow extends StatelessWidget {
  const _SportNumericRow({
    super.key,
    required this.label,
    required this.unit,
    required this.controller,
    required this.decimal,
    required this.titleInk,
    required this.mutedInk,
  });

  final String label;
  final String unit;
  final TextEditingController controller;
  final bool decimal;
  final Color titleInk;
  final Color mutedInk;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Text(label, style: TextStyle(fontSize: 16, color: mutedInk)),
          const Spacer(),
          SizedBox(
            width: 84,
            child: TextField(
              controller: controller,
              textAlign: TextAlign.right,
              keyboardType: TextInputType.numberWithOptions(decimal: decimal),
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                  decimal ? RegExp(r'[0-9.,]') : RegExp(r'[0-9]'),
                ),
              ],
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: titleInk,
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 6),
              ),
              onTap: () {
                if (controller.text == '0') controller.clear();
              },
            ),
          ),
          const SizedBox(width: 8),
          Text(
            unit,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: titleInk,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Thêm hoạt động" screen matching Image 8:
/// - Search bar ("Tìm kiếm hoạt động")
/// - THEO DÕI TỰ ĐỘNG card with Google Health Connect icon & "Kết nối" button
/// - Alphabetical A–Z sport list with right-hand quick-jump letter index
class AddSportActivityScreen extends ConsumerStatefulWidget {
  const AddSportActivityScreen({required this.selectedDate, super.key});
  final DateTime selectedDate;

  @override
  ConsumerState<AddSportActivityScreen> createState() =>
      _AddSportActivityScreenState();
}

class _AddSportActivityScreenState
    extends ConsumerState<AddSportActivityScreen> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool _connectingHealth = false;
  String? _selectedLetter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _connectGoogleHealth() async {
    if (_connectingHealth) return;
    setState(() => _connectingHealth = true);
    try {
      final device = ref.read(wellnessDeviceProvider);
      final perm = await device.requestHealthConnectPermissions();
      ref.invalidate(healthConnectStatusProvider);
      if (!mounted) return;
      if (perm.granted) {
        await syncHealthConnectStepsToCloud(ref);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã kết nối và đồng bộ dữ liệu Google Health.'),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Chưa cấp quyền đọc dữ liệu trên Google Health.'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Thiết bị chưa sẵn sàng kết nối Google Health.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _connectingHealth = false);
    }
  }

  Future<void> _openCustomActivityDialog() async {
    final nameCtrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tạo hoạt động riêng'),
        content: TextField(
          controller: nameCtrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Ví dụ: Bắn cung, Chèo SUP...'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              final v = nameCtrl.text.trim();
              if (v.isNotEmpty) Navigator.pop(ctx, v);
            },
            child: const Text('Tiếp tục'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    if (name == null || !mounted) return;
    final customSport = SportCatalogItem(
      id: 'custom_${name.toLowerCase().replaceAll(' ', '_')}',
      title: name,
      activityType: ActivityType.other,
      defaultMet: 5.0,
      accentColor: const Color(0xFF9C72FF),
      icon: AppIcons.workout,
      imageUrl: '',
      intensities: const [
        SportIntensityOption(label: 'Nhẹ', met: 3.5),
        SportIntensityOption(label: 'Trung bình', met: 5.0),
        SportIntensityOption(label: 'Nặng', met: 7.5),
      ],
    );
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SportActivityLogScreen(
          sport: customSport,
          selectedDate: widget.selectedDate,
        ),
      ),
    );
    if (saved == true && mounted) Navigator.pop(context, true);
  }

  String _groupLetter(String title) {
    final first = title.trim().characters.first.toUpperCase();
    const map = {
      'Đ': 'D',
      'Á': 'A',
      'À': 'A',
      'Ả': 'A',
      'Ã': 'A',
      'Ạ': 'A',
      'Ă': 'A',
      'Â': 'A',
    };
    return map[first] ?? first;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF100F18) : const Color(0xFFF6F6FA);
    final titleInk = isDark ? Colors.white : const Color(0xFF111318);
    final mutedInk = isDark ? Colors.white60 : const Color(0xFF64748B);
    final dividerCol = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.08);
    final hcStatus = ref.watch(healthConnectStatusProvider).value;
    final isConnected = hcStatus?.granted == true;

    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = kAllSportsCatalog
        .where((s) => q.isEmpty || s.title.toLowerCase().contains(q))
        .where(
          (s) =>
              _selectedLetter == null ||
              _groupLetter(s.title) == _selectedLetter,
        )
        .toList()
      ..sort((a, b) => a.title.compareTo(b.title));

    final grouped = <String, List<SportCatalogItem>>{};
    for (final s in filtered) {
      grouped.putIfAbsent(_groupLetter(s.title), () => []).add(s);
    }
    const alphabet = [
      'A',
      'B',
      'C',
      'D',
      'G',
      'L',
      'N',
      'P',
      'Q',
      'V',
      'Y',
    ];

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(AppIcons.chevronLeft),
          onPressed: () => Navigator.pop(context),
        ),
        centerTitle: true,
        title: Text(
          'Thêm hoạt động',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: titleInk,
          ),
        ),
        actions: [
          IconButton(
            key: const ValueKey('add-custom-sport'),
            tooltip: 'Tạo hoạt động riêng',
            onPressed: _openCustomActivityDialog,
            icon: Icon(AppIcons.plus, color: titleInk),
          ),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            controller: _scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 8, 34, 32),
            children: [
              // Search bar
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() => _selectedLetter = null),
                decoration: InputDecoration(
                  hintText: 'Tìm kiếm hoạt động',
                  prefixIcon: Icon(AppIcons.search, color: mutedInk, size: 20),
                  filled: true,
                  fillColor: isDark
                      ? const Color(0xFF1F1E2E)
                      : const Color(0xFFECEEF4),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
              const SizedBox(height: 18),

              // THEO DÕI TỰ ĐỘNG + Google Health Connect card (Image 8)
              Text(
                'THEO DÕI TỰ ĐỘNG',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: mutedInk,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? const [Color(0xFF2B2145), Color(0xFF211B36)]
                        : const [Color(0xFFF1ECFF), Color(0xFFE7DEFF)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFF9C72FF).withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    // Google Health Connect style rounded-square icon
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Center(
                        child: _HealthConnectLogo(),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kết nối Google Health để HealthMate tự theo dõi calo hoạt động cho bạn.',
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.35,
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.9)
                                  : const Color(0xFF1F1B33),
                            ),
                          ),
                          const SizedBox(height: 8),
                          InkWell(
                            key: const ValueKey('connect-google-health-btn'),
                            onTap: _connectingHealth
                                ? null
                                : _connectGoogleHealth,
                            child: Text(
                              _connectingHealth
                                  ? 'Đang kết nối...'
                                  : isConnected
                                  ? 'Đã kết nối · Đồng bộ ngay'
                                  : 'Kết nối',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? const Color(0xFFA97DFF)
                                    : const Color(0xFF6D28D9),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              if (_selectedLetter != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Chip(
                        label: Text('Đang lọc: $_selectedLetter'),
                        onDeleted: () => setState(() => _selectedLetter = null),
                      ),
                    ],
                  ),
                ),

              for (final entry in grouped.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 4),
                  child: Text(
                    entry.key,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: mutedInk,
                    ),
                  ),
                ),
                for (final sport in entry.value) ...[
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 2,
                    ),
                    title: Text(
                      sport.title,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w500,
                        color: titleInk,
                      ),
                    ),
                    trailing: Icon(
                      AppIcons.chevronRight,
                      size: 18,
                      color: mutedInk,
                    ),
                    onTap: () async {
                      final saved = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SportActivityLogScreen(
                            sport: sport,
                            selectedDate: widget.selectedDate,
                          ),
                        ),
                      );
                      if (saved == true && context.mounted) {
                        Navigator.pop(context, true);
                      }
                    },
                  ),
                  Divider(color: dividerCol, height: 1),
                ],
              ],
            ],
          ),
          // Right-hand A–Z quick-jump index bar (matching Image 8)
          Positioned(
            right: 4,
            top: 90,
            bottom: 30,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final letter in alphabet)
                  GestureDetector(
                    onTap: () => setState(() {
                      _selectedLetter =
                          _selectedLetter == letter ? null : letter;
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: Text(
                        letter,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: _selectedLetter == letter
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: _selectedLetter == letter
                              ? const Color(0xFF9C72FF)
                              : mutedInk,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthConnectLogo extends StatelessWidget {
  const _HealthConnectLogo();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(42, 42),
      painter: _HealthConnectLogoPainter(),
    );
  }
}

class _HealthConnectLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Left dark-teal diagonal pill
    canvas.save();
    canvas.translate(w * 0.42, h * 0.50);
    canvas.rotate(-0.65);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w * 0.55, height: h * 0.30),
        Radius.circular(h * 0.15),
      ),
      Paint()
        ..color = const Color(0xFF133A4A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5,
    );
    canvas.restore();

    // Right bright-blue overlapping diagonal pill
    canvas.save();
    canvas.translate(w * 0.58, h * 0.50);
    canvas.rotate(-0.65);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w * 0.55, height: h * 0.30),
        Radius.circular(h * 0.15),
      ),
      Paint()
        ..color = const Color(0xFF4F8DFD)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5,
    );
    canvas.restore();

    // Center dot
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.50),
      3.5,
      Paint()..color = const Color(0xFF4F8DFD),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
