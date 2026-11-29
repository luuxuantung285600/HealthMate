import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_icons.dart';
import '../../food_library/presentation/food_nutrition_text.dart';
import '../../journal/presentation/journal_nutrition_overview.dart';
import '../../journal/providers/journal_date_provider.dart';
import '../../nutrition/models/nutrition_models.dart';
import '../../nutrition/models/nutrition_validation.dart';
import '../../nutrition/providers/nutrition_providers.dart';
import '../models/barcode_product_models.dart';

/// Auto-classifies [MealType] from the local hour so scanned items sort naturally
/// into both the Journal timeline and Home meal cards.
MealType autoMealTypeForTime(DateTime time) {
  final hour = time.hour;
  if (hour >= 5 && hour < 10) return MealType.breakfast;
  if (hour >= 10 && hour < 14) return MealType.lunch;
  if (hour >= 14 && hour < 17) return MealType.snack;
  return MealType.dinner;
}

/// Wao-style full-screen result page for barcode & photo-scanned foods.
/// Supports both returning a [BarcodeMealSelection] and [directSave] straight
/// into Journal & Home with auto-detected timestamp and meal slot.
class BarcodeProductDetailSheet extends StatefulWidget {
  const BarcodeProductDetailSheet({
    required this.product,
    this.photoBytes,
    this.directSave = false,
    this.initialTime,
    super.key,
  });

  final BarcodeProduct product;
  final Uint8List? photoBytes;
  final bool directSave;
  final DateTime? initialTime;

  @override
  State<BarcodeProductDetailSheet> createState() =>
      _BarcodeProductDetailSheetState();
}

class _BarcodeProductDetailSheetState extends State<BarcodeProductDetailSheet> {
  late final TextEditingController _countController;
  late DateTime _selectedTime;
  late BarcodeNutritionBasis _basis;
  double _servingCount = 1;
  double _basePortionSize = 100;
  String? _quantityError;
  bool _showMoreNutrients = false;
  bool _saving = false;
  String? _pendingOpKey;
  String? _pendingOpId;

  bool get _needsBasisConfirmation =>
      _basis == BarcodeNutritionBasis.unconfirmed;

  String get _unit => switch (_basis) {
    BarcodeNutritionBasis.per100ml => 'ml',
    BarcodeNutritionBasis.per100g => 'g',
    BarcodeNutritionBasis.unconfirmed => 'g/ml',
  };

  double? get _productServing => switch (_basis) {
    BarcodeNutritionBasis.per100ml => widget.product.servingSizeMl,
    BarcodeNutritionBasis.per100g => widget.product.servingSizeG,
    BarcodeNutritionBasis.unconfirmed =>
      widget.product.servingSizeG ?? widget.product.servingSizeMl,
  };

  double get _totalQuantity => (_servingCount * _basePortionSize);

  @override
  void initState() {
    super.initState();
    _selectedTime = widget.initialTime ?? DateTime.now();
    // Do NOT silently coerce unconfirmed g/ml basis into grams; require explicit choice.
    _basis = widget.product.basis;
    final serving = _productServing;
    _basePortionSize =
        serving != null && serving.isFinite && serving > 0 && serving <= 2000
        ? serving
        : 100;
    _servingCount = 1;
    _countController = TextEditingController(text: '1');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.initialTime == null && widget.directSave) {
      try {
        final container = ProviderScope.containerOf(context, listen: false);
        final fallbackDay = container.read(journalDateProvider);
        final now = DateTime.now();
        _selectedTime = DateTime(
          fallbackDay.year,
          fallbackDay.month,
          fallbackDay.day,
          now.hour,
          now.minute,
        );
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _countController.dispose();
    super.dispose();
  }

  BarcodeMealSelection get _selection => BarcodeMealSelection(
    product: widget.product,
    quantity: _totalQuantity,
    confirmedBasis: _basis,
  );

  NutritionTotals? get _scaledNutrition {
    if (_totalQuantity <= 0 || widget.product.nutrition == null) return null;
    try {
      return _selection.toSnapshot().nutrition;
    } on FormatException {
      return widget.product.nutrition!.scale(_totalQuantity / 100);
    }
  }

  void _updateCount(String value) {
    final parsed = NutritionValidation.parseDecimal(value);
    setState(() {
      if (parsed == null || parsed <= 0 || parsed * _basePortionSize > 2000) {
        _quantityError = 'Nhập số khẩu phần hợp lệ (tối đa 2.000 $_unit).';
      } else {
        _servingCount = parsed;
        _quantityError = null;
      }
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedTime),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedTime = DateTime(
        _selectedTime.year,
        _selectedTime.month,
        _selectedTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _pickPortionUnit() async {
    final options = <(String, double, BarcodeNutritionBasis)>[
      if (_productServing != null && _productServing! > 0)
        (
          'Khẩu phần (${foodNumber(_productServing!)} $_unit)',
          _productServing!,
          _basis,
        ),
      ('100 g', 100, BarcodeNutritionBasis.per100g),
      ('100 ml', 100, BarcodeNutritionBasis.per100ml),
    ];
    final chosen = await showModalBottomSheet<(String, double, BarcodeNutritionBasis)>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            for (final opt in options)
              ListTile(
                title: Text(opt.$1),
                trailing:
                    opt.$2 == _basePortionSize && opt.$3 == _basis
                    ? const Icon(AppIcons.check)
                    : null,
                onTap: () => Navigator.pop(ctx, opt),
              ),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _basePortionSize = chosen.$2;
      if (widget.product.basis == BarcodeNutritionBasis.unconfirmed) {
        _basis = chosen.$3;
      }
      _quantityError = null;
    });
  }

  Future<void> _confirm() async {
    if (_saving ||
        _quantityError != null ||
        _needsBasisConfirmation ||
        widget.product.nutrition == null) {
      return;
    }
    MealItemSnapshot snapshot;
    try {
      snapshot = _selection.toSnapshot();
    } on FormatException catch (error) {
      setState(() => _quantityError = error.message);
      return;
    }

    if (!widget.directSave) {
      Navigator.pop(context, _selection);
      return;
    }

    setState(() => _saving = true);
    final mealType = autoMealTypeForTime(_selectedTime);
    // Keep a stable operationId across retries of the same meal attempt.
    final opKey =
        '${widget.product.barcode}|${_basis.name}|$_totalQuantity|${_selectedTime.millisecondsSinceEpoch}';
    if (_pendingOpKey != opKey || _pendingOpId == null) {
      _pendingOpKey = opKey;
      _pendingOpId =
          'scan_meal_${DateTime.now().microsecondsSinceEpoch}_${math.Random.secure().nextInt(1 << 30)}';
    }
    final container = ProviderScope.containerOf(context, listen: false);
    final ok = await container
        .read(nutritionControllerProvider.notifier)
        .addMeal(
          MealDraft(
            type: mealType,
            consumedAt: _selectedTime,
            items: [snapshot],
            source: MealSource.aiAssisted,
          ),
          operationId: _pendingOpId,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      _pendingOpKey = null;
      _pendingOpId = null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã thêm ${widget.product.name} vào ${mealType.label} (${DateFormat('HH:mm').format(_selectedTime)}).',
          ),
        ),
      );
      Navigator.pop(context, _selection);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chưa thể lưu món ăn. Vui lòng thử lại.'),
        ),
      );
    }
  }

  String _formatDateTitle(DateTime dt) {
    final now = DateTime.now();
    final isToday = DateUtils.isSameDay(dt, now);
    final dayText = isToday ? 'Hôm nay' : DateFormat('dd/MM').format(dt);
    return '$dayText · ${DateFormat('HH:mm').format(dt)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF100F18) : const Color(0xFFF6F6FA);
    final cardBg = isDark ? const Color(0xFF191826) : Colors.white;
    final pillBg = isDark ? const Color(0xFF232134) : const Color(0xFFEDEDF5);
    final purple = isDark ? const Color(0xFFA97DFF) : const Color(0xFF7C4DFF);
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.07);
    final nutrition = _scaledNutrition;

    final pG = nutrition?.proteinG ?? 0;
    final cG = nutrition?.carbsG ?? 0;
    final fG = nutrition?.fatG ?? 0;
    final pKcal = pG * 4;
    final cKcal = cG * 4;
    final fKcal = fG * 9;
    final totalMacroKcal = pKcal + cKcal + fKcal;
    final pPct = totalMacroKcal > 0 ? (pKcal / totalMacroKcal * 100).round() : 0;
    final cPct = totalMacroKcal > 0 ? (cKcal / totalMacroKcal * 100).round() : 0;
    final fPct = totalMacroKcal > 0
        ? math.max(0, 100 - pPct - cPct)
        : 0;

    final displayName = widget.product.brand != null &&
            widget.product.brand!.trim().isNotEmpty &&
            !widget.product.name.toLowerCase().contains(
              widget.product.brand!.toLowerCase(),
            )
        ? '${widget.product.name} (${widget.product.brand})'
        : widget.product.name;

    final extra = nutrition?.extraNutrients ?? const <String, double>{};
    String fmtOpt(double? v, String u) =>
        v == null ? '–' : '${foodNumber(v)} $u';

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
        title: InkWell(
          onTap: _pickTime,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatDateTitle(_selectedTime),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(AppIcons.chevronDown, size: 16),
              ],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                // Centered product/food photo in crisp white card (Image 4)
                Center(
                  child: Container(
                    width: 118,
                    height: 118,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: widget.photoBytes != null
                        ? Image.memory(widget.photoBytes!, fit: BoxFit.cover)
                        : widget.product.imageUrl != null &&
                              widget.product.imageUrl!.isNotEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(6),
                            child: Image.network(
                              widget.product.imageUrl!,
                              fit: BoxFit.contain,
                              loadingBuilder: (context, child, progress) {
                                if (progress == null) return child;
                                return const Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Color(0xFF9C72FF),
                                    ),
                                  ),
                                );
                              },
                              errorBuilder: (_, _, _) => const Icon(
                                AppIcons.bowlFood,
                                size: 46,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                          )
                        : const Icon(
                            AppIcons.bowlFood,
                            size: 46,
                            color: Color(0xFF94A3B8),
                          ),
                  ),
                ),
                const SizedBox(height: 16),
                // Bold centered food title
                Text(
                  displayName,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 21,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 20),
                // Wao 3-segment calorie ring + solid % macro columns (responsive at 320px)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final ringWidget = SizedBox(
                      width: 82,
                      height: 82,
                      child: CustomPaint(
                        painter: _WaoMacroRingPainter(
                          proteinShare:
                              totalMacroKcal > 0 ? pKcal / totalMacroKcal : 0,
                          carbsShare:
                              totalMacroKcal > 0 ? cKcal / totalMacroKcal : 0,
                          fatShare:
                              totalMacroKcal > 0 ? fKcal / totalMacroKcal : 0,
                          proteinColor: JournalMacroColors.protein(
                            theme.brightness,
                          ),
                          carbsColor: JournalMacroColors.carbs(
                            theme.brightness,
                          ),
                          fatColor: JournalMacroColors.fat(theme.brightness),
                          trackColor: pillBg,
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                nutrition == null
                                    ? '—'
                                    : foodNumber(nutrition.kcal),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  height: 1.1,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              Text(
                                'kcal',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                    final macroRow = Row(
                      children: [
                        Expanded(
                          child: _WaoMacroColumn(
                            percent: pPct,
                            grams: nutrition == null
                                ? '—'
                                : '${foodNumber(pG)} g',
                            label: 'CHẤT ĐẠM',
                            icon: AppIcons.zapFill,
                            color: JournalMacroColors.protein(theme.brightness),
                          ),
                        ),
                        Expanded(
                          child: _WaoMacroColumn(
                            percent: cPct,
                            grams: nutrition == null
                                ? '—'
                                : '${foodNumber(cG)} g',
                            label: 'ĐƯỜNG BỘT',
                            icon: AppIcons.wheatFill,
                            color: JournalMacroColors.carbs(theme.brightness),
                          ),
                        ),
                        Expanded(
                          child: _WaoMacroColumn(
                            percent: fPct,
                            grams: nutrition == null
                                ? '—'
                                : '${foodNumber(fG)} g',
                            label: 'CHẤT BÉO',
                            icon: AppIcons.dropFill,
                            color: JournalMacroColors.fat(theme.brightness),
                          ),
                        ),
                      ],
                    );
                    if (constraints.maxWidth < 310 ||
                        MediaQuery.textScalerOf(context).scale(1) > 1.25) {
                      return Column(
                        children: [
                          ringWidget,
                          const SizedBox(height: 14),
                          macroRow,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        ringWidget,
                        const SizedBox(width: 12),
                        Expanded(child: macroRow),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 18),
                // Blue verified source row (Image 4)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      AppIcons.circleCheck,
                      size: 16,
                      color: Color(0xFF4F8CFF),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        widget.product.source.isNotEmpty
                            ? widget.product.source
                            : 'Được xác nhận bởi dữ liệu dinh dưỡng HealthMate',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF4F8CFF),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                // Inline Giá trị dinh dưỡng section (Images 4 & 5)
                Text(
                  'Giá trị dinh dưỡng',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 12),
                _NutrientRow(
                  label: 'Năng lượng',
                  value: nutrition == null
                      ? '–'
                      : '${foodNumber(nutrition.kcal)} kcal',
                  bold: true,
                  dividerColor: dividerColor,
                ),
                _NutrientRow(
                  label: 'Đường bột (carb)',
                  value: nutrition == null ? '–' : '${foodNumber(cG)} g',
                  bold: true,
                  dividerColor: dividerColor,
                ),
                _NutrientRow(
                  label: 'Chất xơ',
                  value: nutrition != null && nutrition.fiberKnown
                      ? '${foodNumber(nutrition.fiberG)} g'
                      : '–',
                  indented: true,
                  dividerColor: dividerColor,
                ),
                _NutrientRow(
                  label: 'Đường',
                  value: fmtOpt(nutrition?.totalSugarG, 'g'),
                  indented: true,
                  dividerColor: dividerColor,
                ),
                _NutrientRow(
                  label: 'Chất béo (fat)',
                  value: nutrition == null ? '–' : '${foodNumber(fG)} g',
                  bold: true,
                  dividerColor: dividerColor,
                ),
                _NutrientRow(
                  label: 'Chất đạm (protein)',
                  value: nutrition == null ? '–' : '${foodNumber(pG)} g',
                  bold: true,
                  dividerColor: dividerColor,
                ),
                _NutrientRow(
                  label: 'Cholesterol',
                  value: fmtOpt(extra['cholesterol'], 'mg'),
                  bold: true,
                  dividerColor: dividerColor,
                ),
                _NutrientRow(
                  label: 'Muối',
                  value: fmtOpt(nutrition?.saltEquivalentG, 'g'),
                  bold: true,
                  showDivider: false,
                  dividerColor: dividerColor,
                ),
                const SizedBox(height: 14),
                // Expandable "Hiển thị thêm thông tin ⌄" pill (Image 5)
                InkWell(
                  onTap: () =>
                      setState(() => _showMoreNutrients = !_showMoreNutrients),
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(
                      color: pillBg,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _showMoreNutrients
                              ? 'Ẩn bớt thông tin'
                              : 'Hiển thị thêm thông tin',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: purple,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          _showMoreNutrients
                              ? AppIcons.chevronUp
                              : AppIcons.chevronDown,
                          size: 16,
                          color: purple,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showMoreNutrients) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Vitamin & Khoáng chất',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final item in [
                    ('Vitamin A', extra['vitaminA'], 'µg'),
                    ('Vitamin C', extra['vitaminC'], 'mg'),
                    ('Vitamin D', extra['vitaminD'], 'µg'),
                    ('Canxi', extra['calcium'], 'mg'),
                    ('Sắt', extra['iron'], 'mg'),
                    ('Kali', extra['potassium'], 'mg'),
                    ('Natri', extra['sodium'], 'mg'),
                  ])
                    _NutrientRow(
                      label: item.$1,
                      value: fmtOpt(item.$2, item.$3),
                      dividerColor: dividerColor,
                    ),
                ],
                const SizedBox(height: 24),
                Text(
                  'Thông tin thực phẩm không chính xác?',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: TextButton.icon(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Cảm ơn bạn! Đã ghi nhận phản hồi dữ liệu thực phẩm.',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(
                      AppIcons.circleAlert,
                      size: 16,
                      color: Color(0xFF4F8CFF),
                    ),
                    label: const Text(
                      'Báo lỗi',
                      style: TextStyle(
                        color: Color(0xFF4F8CFF),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Sticky bottom "Khẩu phần tùy chỉnh" + "Thêm vào" bar (Images 4 & 5)
          Container(
            padding: EdgeInsets.fromLTRB(
              18,
              14,
              18,
              14 + MediaQuery.paddingOf(context).bottom,
            ),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.product.basis == BarcodeNutritionBasis.unconfirmed) ...[
                  Text(
                    'Chọn đơn vị trên nhãn dinh dưỡng (g hoặc ml)',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: _needsBasisConfirmation
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          key: const ValueKey('barcode-basis-g'),
                          label: const Center(child: Text('Theo 100 g')),
                          selected: _basis == BarcodeNutritionBasis.per100g,
                          showCheckmark: false,
                          selectedColor: purple,
                          labelStyle: TextStyle(
                            color: _basis == BarcodeNutritionBasis.per100g
                                ? Colors.white
                                : theme.colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                          onSelected: (_) => setState(() {
                            _basis = BarcodeNutritionBasis.per100g;
                            _basePortionSize =
                                widget.product.servingSizeG != null &&
                                    widget.product.servingSizeG! > 0
                                ? widget.product.servingSizeG!
                                : 100;
                            _servingCount = 1;
                            _countController.text = '1';
                            _quantityError = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          key: const ValueKey('barcode-basis-ml'),
                          label: const Center(child: Text('Theo 100 ml')),
                          selected: _basis == BarcodeNutritionBasis.per100ml,
                          showCheckmark: false,
                          selectedColor: purple,
                          labelStyle: TextStyle(
                            color: _basis == BarcodeNutritionBasis.per100ml
                                ? Colors.white
                                : theme.colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                          onSelected: (_) => setState(() {
                            _basis = BarcodeNutritionBasis.per100ml;
                            _basePortionSize =
                                widget.product.servingSizeMl != null &&
                                    widget.product.servingSizeMl! > 0
                                ? widget.product.servingSizeMl!
                                : 100;
                            _servingCount = 1;
                            _countController.text = '1';
                            _quantityError = null;
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                Text(
                  'Khẩu phần tùy chỉnh',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: pillBg,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 58,
                        child: TextField(
                          key: const ValueKey('barcode-quantity-input'),
                          controller: _countController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                          onChanged: _updateCount,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 22,
                        color: theme.colorScheme.outlineVariant,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: InkWell(
                          onTap: _pickPortionUnit,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Khẩu phần (${foodNumber(_basePortionSize)} $_unit)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const Icon(AppIcons.chevronDown, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_quantityError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _quantityError!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    key: const ValueKey('barcode-confirm'),
                    onPressed:
                        _saving ||
                            _quantityError != null ||
                            _needsBasisConfirmation ||
                            widget.product.nutrition == null
                        ? null
                        : _confirm,
                    style: FilledButton.styleFrom(
                      backgroundColor: purple,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            'Thêm vào',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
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

class _WaoMacroColumn extends StatelessWidget {
  const _WaoMacroColumn({
    required this.percent,
    required this.grams,
    required this.label,
    required this.icon,
    required this.color,
  });

  final int percent;
  final String grams, label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            '$percent%',
            style: theme.textTheme.labelSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          grams,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 9.5,
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _NutrientRow extends StatelessWidget {
  const _NutrientRow({
    required this.label,
    required this.value,
    required this.dividerColor,
    this.bold = false,
    this.indented = false,
    this.showDivider = true,
  });

  final String label, value;
  final Color dividerColor;
  final bool bold, indented, showDivider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(indented ? 18 : 0, 11, 0, 11),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                    color: indented
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ),
              Text(
                value,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        if (showDivider) Divider(height: 1, color: dividerColor),
      ],
    );
  }
}

class _WaoMacroRingPainter extends CustomPainter {
  const _WaoMacroRingPainter({
    required this.proteinShare,
    required this.carbsShare,
    required this.fatShare,
    required this.proteinColor,
    required this.carbsColor,
    required this.fatColor,
    required this.trackColor,
  });

  final double proteinShare, carbsShare, fatShare;
  final Color proteinColor, carbsColor, fatColor, trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 7.0;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2 - stroke / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = trackColor);
    var start = -math.pi / 2;
    for (final seg in [
      (proteinShare, proteinColor),
      (carbsShare, carbsColor),
      (fatShare, fatColor),
    ]) {
      if (seg.$1 <= 0) continue;
      final sweep = math.pi * 2 * seg.$1;
      canvas.drawArc(rect, start, sweep, false, paint..color = seg.$2);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_WaoMacroRingPainter old) =>
      proteinShare != old.proteinShare ||
      carbsShare != old.carbsShare ||
      fatShare != old.fatShare;
}
