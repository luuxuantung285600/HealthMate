import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_icons.dart';
import '../../../shared/providers/local_clock_provider.dart';
import '../../nutrition/models/extra_nutrients.dart';
import '../../nutrition/models/nutrition_models.dart';
import '../../nutrition/providers/nutrition_providers.dart';
import '../models/food_library_models.dart';
import '../providers/food_library_providers.dart';

/// Opens the 2-step "Tạo thực phẩm" screen matching the Wao layout on
/// HealthMate's clean Light/Dark neutral canvas (no purple background).
Future<PersonalFood?> openCreateCustomFoodScreen(
  BuildContext context, {
  PersonalFood? initialFood,
  DateTime? logTime,
  MealType? logMealType,
}) {
  return Navigator.of(context, rootNavigator: true).push<PersonalFood>(
    MaterialPageRoute<PersonalFood>(
      builder: (_) => CreateCustomFoodScreen(
        initialFood: initialFood,
        logTime: logTime,
        logMealType: logMealType,
      ),
    ),
  );
}

class CreateCustomFoodScreen extends ConsumerStatefulWidget {
  const CreateCustomFoodScreen({
    this.initialFood,
    this.logTime,
    this.logMealType,
    super.key,
  });

  final PersonalFood? initialFood;
  final DateTime? logTime;
  final MealType? logMealType;

  @override
  ConsumerState<CreateCustomFoodScreen> createState() =>
      _CreateCustomFoodScreenState();
}

class _CreateCustomFoodScreenState
    extends ConsumerState<CreateCustomFoodScreen> {
  static const _servingUnits = ['g', 'ml', 'khẩu phần', 'cái', 'chén', 'tô'];
  static const _energyUnits = ['kcal', 'kJ'];
  static const _saltModes = ['Muối', 'Natri'];

  static const _vitaminFields = [
    (nutrient: ExtraNutrient.vitaminA, label: 'Vitamin A', unit: 'mcg'),
    (nutrient: ExtraNutrient.vitaminB1, label: 'Vitamin B1', unit: 'mg'),
    (nutrient: ExtraNutrient.vitaminB2, label: 'Vitamin B2', unit: 'mg'),
    (nutrient: ExtraNutrient.vitaminB5, label: 'Vitamin B5', unit: 'mg'),
    (nutrient: ExtraNutrient.vitaminB6, label: 'Vitamin B6', unit: 'mg'),
    (nutrient: ExtraNutrient.folate, label: 'Vitamin B9', unit: 'mcg'),
    (nutrient: ExtraNutrient.vitaminB12, label: 'Vitamin B12', unit: 'mcg'),
    (nutrient: ExtraNutrient.vitaminC, label: 'Vitamin C', unit: 'mg'),
    (nutrient: ExtraNutrient.vitaminD, label: 'Vitamin D', unit: 'mcg'),
    (nutrient: ExtraNutrient.vitaminE, label: 'Vitamin E', unit: 'mg'),
    (nutrient: ExtraNutrient.biotin, label: 'Vitamin H', unit: 'mcg'),
    (nutrient: ExtraNutrient.vitaminK, label: 'Vitamin K', unit: 'mcg'),
    (nutrient: ExtraNutrient.vitaminB3, label: 'Vitamin PP', unit: 'mg'),
  ];

  static const _mineralFields = [
    (nutrient: ExtraNutrient.alphaCarotene, label: 'Alpha caroten', unit: 'mcg'),
    (nutrient: ExtraNutrient.betaCarotene, label: 'Beta carotene', unit: 'mcg'),
    (nutrient: ExtraNutrient.calcium, label: 'Canxi', unit: 'mg'),
    (nutrient: ExtraNutrient.cholesterol, label: 'Cholesterol', unit: 'mg'),
    (nutrient: ExtraNutrient.copper, label: 'Đồng', unit: 'mcg'),
    (nutrient: ExtraNutrient.folicAcid, label: 'Folat', unit: 'mcg'),
    (nutrient: ExtraNutrient.iron, label: 'Sắt', unit: 'mg'),
    (nutrient: ExtraNutrient.lycopene, label: 'Lycopen', unit: 'mcg'),
    (nutrient: ExtraNutrient.magnesium, label: 'Magie', unit: 'mg'),
    (nutrient: ExtraNutrient.manganese, label: 'Mangan', unit: 'mg'),
    (nutrient: ExtraNutrient.phosphorus, label: 'Photpho', unit: 'mg'),
    (nutrient: ExtraNutrient.potassium, label: 'Kali', unit: 'mg'),
    (nutrient: ExtraNutrient.selenium, label: 'Selen', unit: 'mcg'),
    (nutrient: ExtraNutrient.zinc, label: 'Kẽm', unit: 'mg'),
  ];

  int _step = 0;
  bool _showMicros = false;
  bool _saving = false;
  String? _error;

  Uint8List? _photoBytes;
  String _servingUnit = 'g';
  String _energyUnit = 'kcal';
  String _saltMode = 'Muối';

  late final TextEditingController _nameCtrl;
  late final TextEditingController _massCtrl;
  late final TextEditingController _energyCtrl;
  late final TextEditingController _carbsCtrl;
  late final TextEditingController _fiberCtrl;
  late final TextEditingController _sugarCtrl;
  late final TextEditingController _fatCtrl;
  late final TextEditingController _proteinCtrl;
  late final TextEditingController _saltCtrl;
  late final Map<ExtraNutrient, TextEditingController> _microCtrls;

  @override
  void initState() {
    super.initState();
    final f = widget.initialFood;
    final n = f?.per100g;
    final serving = f?.defaultServingGrams ?? 100;
    final scale = serving / 100.0;

    String fmt(double? v) {
      if (v == null || v <= 0) return '';
      final scaled = v * scale;
      return scaled == scaled.roundToDouble()
          ? scaled.round().toString()
          : scaled.toStringAsFixed(1);
    }

    _nameCtrl = TextEditingController(text: f?.name ?? '')
      ..addListener(() => setState(() {}));
    _massCtrl = TextEditingController(
      text: serving == serving.roundToDouble()
          ? serving.round().toString()
          : serving.toStringAsFixed(1),
    )..addListener(() => setState(() {}));
    _energyCtrl = TextEditingController(text: fmt(n?.kcal))
      ..addListener(() => setState(() {}));
    _carbsCtrl = TextEditingController(text: fmt(n?.carbsG));
    _fiberCtrl = TextEditingController(
      text: n?.fiberKnown == true ? fmt(n?.fiberG) : '',
    );
    _sugarCtrl = TextEditingController(
      text: fmt(n?.extraNutrients[ExtraNutrient.sugar.name]),
    );
    _fatCtrl = TextEditingController(text: fmt(n?.fatG));
    _proteinCtrl = TextEditingController(text: fmt(n?.proteinG));
    final sodiumMg = n?.extraNutrients[ExtraNutrient.sodium.name];
    _saltCtrl = TextEditingController(
      text: sodiumMg != null && sodiumMg > 0
          ? fmt(sodiumMg * 2.5 / 1000.0)
          : '',
    );

    _microCtrls = {
      for (final field in [..._vitaminFields, ..._mineralFields])
        field.nutrient: TextEditingController(
          text: fmt(n?.extraNutrients[field.nutrient.name]),
        ),
    };
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _massCtrl.dispose();
    _energyCtrl.dispose();
    _carbsCtrl.dispose();
    _fiberCtrl.dispose();
    _sugarCtrl.dispose();
    _fatCtrl.dispose();
    _proteinCtrl.dispose();
    _saltCtrl.dispose();
    for (final c in _microCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  double? _parseNum(String raw) {
    final cleaned = raw.trim().replaceAll(',', '.');
    if (cleaned.isEmpty) return null;
    final parsed = double.tryParse(cleaned);
    if (parsed == null || !parsed.isFinite || parsed < 0) return null;
    return parsed;
  }

  bool get _canProceedStep1 => _nameCtrl.text.trim().length >= 2;

  bool get _canSaveStep2 {
    final mass = _parseNum(_massCtrl.text);
    final energy = _parseNum(_energyCtrl.text);
    return _canProceedStep1 && mass != null && mass > 0 && energy != null;
  }

  Future<void> _pickImage() async {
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
            if (_photoBytes != null)
              ListTile(
                leading: const Icon(AppIcons.x),
                title: const Text('Xóa ảnh hiện tại'),
                onTap: () {
                  setState(() => _photoBytes = null);
                  Navigator.pop(ctx);
                },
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
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể mở ảnh trên thiết bị này.')),
      );
    }
  }

  Future<void> _pickOption({
    required String title,
    required List<String> options,
    required String current,
    required ValueChanged<String> onSelected,
  }) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(
                title,
                style: Theme.of(
                  ctx,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            for (final opt in options)
              ListTile(
                title: Text(opt),
                trailing: opt == current
                    ? Icon(
                        AppIcons.checkBold,
                        color: Theme.of(ctx).colorScheme.primary,
                      )
                    : null,
                onTap: () => Navigator.pop(ctx, opt),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) onSelected(picked);
  }

  PersonalFood _buildPersonalFood() {
    final name = _nameCtrl.text.trim();
    final mass = _parseNum(_massCtrl.text) ?? 100;
    final grams = mass.clamp(1.0, 10000.0);
    final toPer100g = 100.0 / grams;

    final rawEnergy = _parseNum(_energyCtrl.text) ?? 0;
    final kcalPerServing = _energyUnit == 'kJ' ? rawEnergy / 4.184 : rawEnergy;

    final carbs = _parseNum(_carbsCtrl.text) ?? 0;
    final fat = _parseNum(_fatCtrl.text) ?? 0;
    final protein = _parseNum(_proteinCtrl.text) ?? 0;
    final fiber = _parseNum(_fiberCtrl.text);
    final sugar = _parseNum(_sugarCtrl.text);
    final saltRaw = _parseNum(_saltCtrl.text);

    final extras = <String, double>{};
    if (sugar != null) {
      extras[ExtraNutrient.sugar.name] = (sugar * toPer100g).clamp(
        0,
        ExtraNutrient.sugar.maximum,
      );
    }
    if (saltRaw != null) {
      // Salt (g) -> Sodium (mg): 1g salt ~= 400mg sodium
      final sodiumMg = _saltMode == 'Muối' ? saltRaw * 400.0 : saltRaw;
      extras[ExtraNutrient.sodium.name] = (sodiumMg * toPer100g).clamp(
        0,
        ExtraNutrient.sodium.maximum,
      );
    }
    for (final entry in _microCtrls.entries) {
      final val = _parseNum(entry.value.text);
      if (val != null) {
        extras[entry.key.name] = (val * toPer100g).clamp(0, entry.key.maximum);
      }
    }

    final per100g = NutritionTotals(
      kcal: (kcalPerServing * toPer100g).clamp(0, 9999),
      proteinG: (protein * toPer100g).clamp(0, 999),
      carbsG: (carbs * toPer100g).clamp(0, 999),
      fatG: (fat * toPer100g).clamp(0, 999),
      fiberG: fiber == null ? 0 : (fiber * toPer100g).clamp(0, 100),
      fiberKnown: fiber != null,
      extraNutrients: extras,
    );

    final id =
        widget.initialFood?.id ??
        'custom-${DateTime.now().millisecondsSinceEpoch}';
    final servingLabel = _servingUnit == 'g'
        ? '1 khẩu phần (${grams.round()} g)'
        : '1 $_servingUnit';

    final food = PersonalFood(
      id: id,
      name: name,
      per100g: per100g,
      defaultServingGrams: grams,
      servingLabel: servingLabel,
      servingGrams: grams,
      sourceLabel: 'Người dùng tạo',
      isEstimated: true,
    );
    food.validate();
    return food;
  }

  Future<void> _save({required bool alsoLog}) async {
    if (_saving || !_canSaveStep2) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final food = _buildPersonalFood();
      final saved = await ref
          .read(foodLibraryControllerProvider.notifier)
          .save(food, create: widget.initialFood == null);
      if (!mounted) return;
      if (!saved) {
        final err = ref.read(foodLibraryControllerProvider).error;
        setState(() {
          _error = err is FoodLibraryFailure
              ? err.message
              : 'Chưa lưu được thực phẩm. Hãy kiểm tra lại thông tin.';
        });
        return;
      }

      if (alsoLog) {
        final now = widget.logTime ?? ref.read(currentLocalTimeProvider)();
        final mealType =
            widget.logMealType ??
            (now.hour < 11
                ? MealType.breakfast
                : now.hour < 15
                ? MealType.lunch
                : now.hour < 21
                ? MealType.dinner
                : MealType.snack);
        final snapshot = MealItemSnapshot.fromCatalog(
          food.asFood(),
          food.defaultServingGrams,
        );
        await ref.read(nutritionControllerProvider.notifier).addMeal(
          MealDraft(
            type: mealType,
            consumedAt: now,
            items: [snapshot],
            source: MealSource.manual,
          ),
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            alsoLog
                ? 'Đã lưu "${food.name}" và ghi vào nhật ký.'
                : 'Đã lưu "${food.name}" vào mục Tạo bởi tôi.',
          ),
        ),
      );
      Navigator.of(context).pop(food);
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Chưa lưu được thực phẩm. Vui lòng thử lại sau.',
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
    final subBg = isDark ? const Color(0xFF1E2230) : const Color(0xFFEDF0F6);
    final borderCol = isDark
        ? const Color(0xFF282D3D)
        : const Color(0xFFE2E6F0);
    final accent = isDark ? const Color(0xFF8B5CF6) : const Color(0xFF6D28D9);

    return Scaffold(
      backgroundColor: canvasBg,
      appBar: AppBar(
        backgroundColor: canvasBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(AppIcons.chevronLeft),
          onPressed: () {
            if (_step == 1) {
              setState(() => _step = 0);
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
        title: const Text(
          'Tạo thực phẩm',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
      ),
      body: Column(
        children: [
          // 2-step progress bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: _step == 0 ? 0.5 : 1.0,
                minHeight: 5,
                color: accent,
                backgroundColor: subBg,
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _error!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          Expanded(
            child: _step == 0
                ? _buildStep1(theme, isDark, cardBg, subBg, borderCol, accent)
                : _buildStep2(theme, isDark, cardBg, subBg, borderCol, accent),
          ),
          // Sticky bottom action bar
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              decoration: BoxDecoration(
                color: canvasBg,
                border: Border(top: BorderSide(color: borderCol)),
              ),
              child: _step == 0
                  ? SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton(
                        key: const ValueKey('create-food-next'),
                        onPressed: _canProceedStep1
                            ? () => setState(() => _step = 1)
                            : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: const Text(
                          'Tiếp tục',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton(
                              key: const ValueKey('create-food-save-only'),
                              onPressed: !_saving && _canSaveStep2
                                  ? () => _save(alsoLog: false)
                                  : null,
                              style: OutlinedButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                side: BorderSide(color: borderCol),
                              ),
                              child: Text(
                                _saving ? 'Đang lưu...' : 'Lưu thực phẩm',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: FilledButton(
                              key: const ValueKey('create-food-save-and-log'),
                              onPressed: !_saving && _canSaveStep2
                                  ? () => _save(alsoLog: true)
                                  : null,
                              style: FilledButton.styleFrom(
                                backgroundColor: accent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              child: const Text(
                                'Lưu và ghi',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep1(
    ThemeData theme,
    bool isDark,
    Color cardBg,
    Color subBg,
    Color borderCol,
    Color accent,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
      children: [
        Text(
          'Hình ảnh',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 18),
        Center(
          child: GestureDetector(
            onTap: _pickImage,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: borderCol),
              ),
              clipBehavior: Clip.antiAlias,
              child: _photoBytes != null
                  ? Image.memory(_photoBytes!, fit: BoxFit.cover)
                  : Icon(
                      AppIcons.bowlFood,
                      size: 56,
                      color: theme.colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.55,
                      ),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: TextButton.icon(
            onPressed: _pickImage,
            icon: Icon(AppIcons.plus, size: 18, color: accent),
            label: Text(
              'Tải ảnh mới',
              style: theme.textTheme.titleSmall?.copyWith(
                color: accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Thông tin thực phẩm',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderCol),
          ),
          child: Row(
            children: [
              _RequiredLabel(label: 'Tên thực phẩm'),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  key: const ValueKey('create-food-name'),
                  controller: _nameCtrl,
                  textAlign: TextAlign.right,
                  textInputAction: TextInputAction.done,
                  decoration: _plainInputDecoration('Nhập tên thực phẩm'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep2(
    ThemeData theme,
    bool isDark,
    Color cardBg,
    Color subBg,
    Color borderCol,
    Color accent,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        Text(
          'Giá trị dinh dưỡng được tính cho',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderCol),
          ),
          child: Row(
            children: [
              _RequiredLabel(label: 'Khối lượng'),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  key: const ValueKey('create-food-mass'),
                  controller: _massCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textAlign: TextAlign.right,
                  decoration: _plainInputDecoration('100'),
                ),
              ),
              const SizedBox(width: 10),
              _UnitPill(
                label: _servingUnit,
                bg: subBg,
                onTap: () => _pickOption(
                  title: 'Đơn vị khẩu phần',
                  options: _servingUnits,
                  current: _servingUnit,
                  onSelected: (v) => setState(() => _servingUnit = v),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Giá trị dinh dưỡng',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            children: [
              // Energy row with kcal / kJ pill
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    _RequiredLabel(label: 'Năng lượng'),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('create-food-energy'),
                        controller: _energyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textAlign: TextAlign.right,
                        decoration: _plainInputDecoration('200'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    _UnitPill(
                      label: _energyUnit,
                      bg: subBg,
                      onTap: () => _pickOption(
                        title: 'Đơn vị năng lượng',
                        options: _energyUnits,
                        current: _energyUnit,
                        onSelected: (v) => setState(() => _energyUnit = v),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: borderCol),
              _NutrientInputRow(
                label: 'Đường bột',
                unit: 'gram',
                hint: '10',
                controller: _carbsCtrl,
                fieldKey: const ValueKey('create-food-carbs'),
              ),
              Divider(height: 1, color: borderCol),
              _NutrientInputRow(
                label: 'Chất xơ',
                unit: 'gram',
                hint: '2',
                indent: true,
                controller: _fiberCtrl,
              ),
              Divider(height: 1, color: borderCol),
              _NutrientInputRow(
                label: 'Tổng lượng đường',
                unit: 'gram',
                hint: '5',
                indent: true,
                controller: _sugarCtrl,
              ),
              Divider(height: 1, color: borderCol),
              _NutrientInputRow(
                label: 'Chất béo',
                unit: 'gram',
                hint: '10',
                controller: _fatCtrl,
                fieldKey: const ValueKey('create-food-fat'),
              ),
              Divider(height: 1, color: borderCol),
              _NutrientInputRow(
                label: 'Chất đạm',
                unit: 'gram',
                hint: '10',
                controller: _proteinCtrl,
                fieldKey: const ValueKey('create-food-protein'),
              ),
              Divider(height: 1, color: borderCol),
              // Salt / Sodium row
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    _UnitPill(
                      label: _saltMode,
                      bg: subBg,
                      onTap: () => _pickOption(
                        title: 'Loại chỉ số',
                        options: _saltModes,
                        current: _saltMode,
                        onSelected: (v) => setState(() => _saltMode = v),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _saltCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textAlign: TextAlign.right,
                        decoration: _plainInputDecoration('0'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 44,
                      child: Text(
                        _saltMode == 'Muối' ? 'gram' : 'mg',
                        textAlign: TextAlign.right,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_showMicros) ...[
          const SizedBox(height: 22),
          Text(
            'Vitamin',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              children: [
                for (var i = 0; i < _vitaminFields.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: borderCol),
                  _NutrientInputRow(
                    label: _vitaminFields[i].label,
                    unit: _vitaminFields[i].unit,
                    hint: '0',
                    controller: _microCtrls[_vitaminFields[i].nutrient]!,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text(
            'Khoáng chất',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              children: [
                for (var i = 0; i < _mineralFields.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: borderCol),
                  _NutrientInputRow(
                    label: _mineralFields[i].label,
                    unit: _mineralFields[i].unit,
                    hint: '0',
                    controller: _microCtrls[_mineralFields[i].nutrient]!,
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Center(
          child: InkWell(
            onTap: () => setState(() => _showMicros = !_showMicros),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: subBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _showMicros ? 'Ẩn thông tin' : 'Xem thêm Vitamin & Khoáng chất',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    _showMicros ? AppIcons.chevronUp : AppIcons.chevronDown,
                    size: 16,
                    color: accent,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

InputDecoration _plainInputDecoration(String hint) => InputDecoration(
  hintText: hint,
  filled: false,
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
  isDense: true,
  contentPadding: const EdgeInsets.symmetric(vertical: 8),
);

class _RequiredLabel extends StatelessWidget {
  const _RequiredLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: label),
          TextSpan(
            text: ' *',
            style: base?.copyWith(
              color: const Color(0xFFEF4444),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _UnitPill extends StatelessWidget {
  const _UnitPill({required this.label, required this.bg, required this.onTap});
  final String label;
  final Color bg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(AppIcons.chevronRight, size: 14),
            ],
          ),
        ),
      ),
    );
  }
}

class _NutrientInputRow extends StatelessWidget {
  const _NutrientInputRow({
    required this.label,
    required this.unit,
    required this.hint,
    required this.controller,
    this.indent = false,
    this.fieldKey,
  });

  final String label;
  final String unit;
  final String hint;
  final TextEditingController controller;
  final bool indent;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(indent ? 16 : 0, 8, 0, 8),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: indent ? FontWeight.w500 : FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: TextField(
              key: fieldKey,
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textAlign: TextAlign.right,
              decoration: _plainInputDecoration(hint),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 44,
            child: Text(
              unit,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
