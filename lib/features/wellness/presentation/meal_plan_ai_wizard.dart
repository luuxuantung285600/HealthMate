import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_icons.dart';
import '../../nutrition/models/nutrition_models.dart';
import '../models/meal_plan_suggestion.dart';

/// Launches the 9-step interactive AI Meal Plan wizard (matching the 9 questions
/// + "cooking" progress animation) and returns [MealPlanPreferences] on completion.
Future<MealPlanPreferences?> openMealPlanAiWizard(BuildContext context) {
  return Navigator.of(context, rootNavigator: true).push<MealPlanPreferences>(
    MaterialPageRoute<MealPlanPreferences>(
      builder: (_) => const MealPlanAiWizardScreen(),
    ),
  );
}

class MealPlanAiWizardScreen extends StatefulWidget {
  const MealPlanAiWizardScreen({super.key});

  @override
  State<MealPlanAiWizardScreen> createState() => _MealPlanAiWizardScreenState();
}

class _MealPlanAiWizardScreenState extends State<MealPlanAiWizardScreen> {
  static const _totalSteps = 9;
  int _step = 0;

  String? _macroMode;
  String? _eatingStyle;
  String? _cookingMode;
  String? _prepTime;
  String? _budgetTier;
  final Set<String> _allergies = {};
  final Set<String> _preferredProteins = {};
  final Set<MealType> _selectedMeals = {
    MealType.breakfast,
    MealType.lunch,
    MealType.dinner,
    MealType.snack,
  };
  int _daysCount = 7;

  bool _isCooking = false;
  double _cookProgress = 0.0;
  Timer? _cookTimer;

  @override
  void dispose() {
    _cookTimer?.cancel();
    super.dispose();
  }

  bool get _canContinue => switch (_step) {
    0 => _macroMode != null,
    1 => _eatingStyle != null,
    2 => _cookingMode != null,
    3 => _prepTime != null,
    4 => _budgetTier != null,
    5 => true, // allergies optional ("Tôi không bị dị ứng")
    6 => true, // proteins optional ("Tôi thích mọi thứ")
    7 => _selectedMeals.isNotEmpty,
    8 => _daysCount >= 1 && _daysCount <= 7,
    _ => false,
  };

  void _next() {
    if (_step < _totalSteps - 1) {
      setState(() => _step++);
    } else {
      _startCooking();
    }
  }

  void _back() {
    if (_isCooking) return;
    if (_step > 0) {
      setState(() => _step--);
    } else {
      Navigator.pop(context);
    }
  }

  void _startCooking() {
    setState(() {
      _isCooking = true;
      _cookProgress = 0.05;
    });
    _cookTimer?.cancel();
    _cookTimer = Timer.periodic(const Duration(milliseconds: 60), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _cookProgress = (_cookProgress + 0.035).clamp(0.0, 1.0));
      if (_cookProgress >= 1.0) {
        t.cancel();
        final prefs = MealPlanPreferences(
          macroMode: _macroMode ?? 'balanced',
          eatingStyle: _eatingStyle ?? 'flexible',
          cookingMode: _cookingMode ?? 'fresh_each',
          prepTime: _prepTime ?? 'quick',
          budgetTier: _budgetTier ?? 'standard',
          allergies: Set<String>.from(_allergies),
          preferredProteins: Set<String>.from(_preferredProteins),
          selectedMeals: Set<MealType>.from(_selectedMeals),
          daysCount: _daysCount,
        );
        Navigator.pop(context, prefs);
      }
    });
  }

  String get _questionText => switch (_step) {
    0 => 'Bạn muốn ăn chế độ nào?',
    1 => 'Phong cách ăn uống thường ngày của bạn?',
    2 => 'Với việc nấu ăn trong ngày, bạn thường chọn cách nào?',
    3 => 'Bạn thường mất bao lâu để chuẩn bị một bữa ăn?',
    4 => 'Bữa ăn hằng ngày của bạn thường ở mức nào?',
    5 => 'Bạn có bị dị ứng với bất kỳ nguyên liệu nào không?',
    6 => 'Bạn muốn ưu tiên các nguồn đạm nào?',
    7 => 'Bạn thường ăn các bữa nào trong ngày?',
    8 => 'Bạn muốn tạo thực đơn trong bao lâu?',
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0E0D16) : const Color(0xFFF6F6FA);
    final cardBg = isDark ? const Color(0xFF1A1927) : Colors.white;
    final titleInk = isDark ? Colors.white : const Color(0xFF111318);
    final mutedInk = isDark ? Colors.white70 : const Color(0xFF64748B);
    final accent = isDark ? const Color(0xFF9C72FF) : const Color(0xFF7C4DFF);

    if (_isCooking) {
      return _CookingProgressView(
        bg: bg,
        titleInk: titleInk,
        mutedInk: mutedInk,
        accent: accent,
        progress: _cookProgress,
        daysCount: _daysCount,
        onCancel: () {
          _cookTimer?.cancel();
          Navigator.pop(context);
        },
      );
    }

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(AppIcons.chevronLeft, color: titleInk),
          onPressed: _back,
        ),
        title: ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: (_step + 1) / _totalSteps,
            minHeight: 6,
            backgroundColor: isDark
                ? Colors.white.withValues(alpha: 0.12)
                : Colors.black.withValues(alpha: 0.08),
            valueColor: AlwaysStoppedAnimation<Color>(accent),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                children: [
                  // Assistant bubble + question
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(AppIcons.chatbot, color: accent, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white : Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Text(
                            _questionText,
                            style: const TextStyle(
                              color: Color(0xFF111318),
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _buildStepBody(
                    cardBg: cardBg,
                    titleInk: titleInk,
                    mutedInk: mutedInk,
                    accent: accent,
                    isDark: isDark,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: FilledButton(
                key: const ValueKey('meal-wizard-next'),
                onPressed: _canContinue ? _next : null,
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: isDark
                      ? const Color(0xFF232234)
                      : const Color(0xFFE2E8F0),
                  minimumSize: const Size.fromHeight(52),
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  _step == _totalSteps - 1
                      ? 'Gợi ý thực đơn'
                      : _step == 5 && _allergies.isEmpty
                      ? 'Tôi không bị dị ứng'
                      : _step == 6 && _preferredProteins.isEmpty
                      ? 'Tôi thích mọi thứ'
                      : 'Tiếp tục',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepBody({
    required Color cardBg,
    required Color titleInk,
    required Color mutedInk,
    required Color accent,
    required bool isDark,
  }) {
    switch (_step) {
      case 0:
        return Column(
          children: [
            _WizardOptionCard(
              title: 'Ít tinh bột - Tăng đạm',
              subtitle:
                  'Giàu đạm, ít carb, hỗ trợ duy trì khối cơ. Thích hợp cho người tập luyện.',
              icon: AppIcons.protein,
              selected: _macroMode == 'low_carb_high_protein',
              cardBg: cardBg,
              titleInk: titleInk,
              mutedInk: mutedInk,
              accent: accent,
              onTap: () =>
                  setState(() => _macroMode = 'low_carb_high_protein'),
            ),
            _WizardOptionCard(
              title: 'Cân bằng',
              subtitle:
                  'Phân bổ đều carb, đạm, chất béo. Phù hợp với hầu hết mọi người.',
              icon: AppIcons.nutrition,
              selected: _macroMode == 'balanced',
              cardBg: cardBg,
              titleInk: titleInk,
              mutedInk: mutedInk,
              accent: accent,
              onTap: () => setState(() => _macroMode = 'balanced'),
            ),
            _WizardOptionCard(
              title: 'Keto',
              subtitle:
                  'Giàu chất béo, rất ít tinh bột, đủ đạm. Dành cho người ăn kiêng low-carb nghiêm ngặt.',
              icon: AppIcons.droplet,
              selected: _macroMode == 'keto',
              cardBg: cardBg,
              titleInk: titleInk,
              mutedInk: mutedInk,
              accent: accent,
              onTap: () => setState(() => _macroMode = 'keto'),
            ),
          ],
        );
      case 1:
        return Column(
          children: [
            _WizardOptionCard(
              title: 'Bữa ăn truyền thống',
              subtitle:
                  'Cơm là phần không thể thiếu trong các bữa ăn, bên cạnh đó thêm món mặn, canh.',
              selected: _eatingStyle == 'traditional',
              cardBg: cardBg,
              titleInk: titleInk,
              mutedInk: mutedInk,
              accent: accent,
              onTap: () => setState(() => _eatingStyle = 'traditional'),
            ),
            _WizardOptionCard(
              title: 'Bữa ăn linh hoạt',
              subtitle:
                  'Có thể thay đổi món giữa cơm, bún, phở hoặc các món khác.',
              selected: _eatingStyle == 'flexible',
              cardBg: cardBg,
              titleInk: titleInk,
              mutedInk: mutedInk,
              accent: accent,
              onTap: () => setState(() => _eatingStyle = 'flexible'),
            ),
          ],
        );
      case 2:
        return Column(
          children: [
            _WizardOptionCard(
              title: 'Nấu một lần, dùng cả ngày',
              subtitle:
                  'Dùng chung món cho các bữa chính trong ngày nhằm tiết kiệm thời gian.',
              selected: _cookingMode == 'cook_once',
              cardBg: cardBg,
              titleInk: titleInk,
              mutedInk: mutedInk,
              accent: accent,
              onTap: () => setState(() => _cookingMode = 'cook_once'),
            ),
            _WizardOptionCard(
              title: 'Biến tấu nguyên liệu',
              subtitle:
                  'Dùng chung nguyên liệu chính, nhưng mỗi bữa biến tấu thành món khác nhau.',
              selected: _cookingMode == 'remix',
              cardBg: cardBg,
              titleInk: titleInk,
              mutedInk: mutedInk,
              accent: accent,
              onTap: () => setState(() => _cookingMode = 'remix'),
            ),
            _WizardOptionCard(
              title: 'Đổi mới từng bữa ăn',
              subtitle:
                  'Sử dụng nguyên liệu riêng biệt và nấu mới hoàn toàn cho từng bữa.',
              selected: _cookingMode == 'fresh_each',
              cardBg: cardBg,
              titleInk: titleInk,
              mutedInk: mutedInk,
              accent: accent,
              onTap: () => setState(() => _cookingMode = 'fresh_each'),
            ),
          ],
        );
      case 3:
        return Column(
          children: [
            _WizardOptionCard(
              title: 'Nhanh gọn lẹ (< 30 phút)',
              icon: AppIcons.clock3,
              selected: _prepTime == 'quick',
              cardBg: cardBg,
              titleInk: titleInk,
              mutedInk: mutedInk,
              accent: accent,
              onTap: () => setState(() => _prepTime = 'quick'),
            ),
            _WizardOptionCard(
              title: 'Vừa phải (30–60 phút)',
              icon: AppIcons.cookingPot,
              selected: _prepTime == 'medium',
              cardBg: cardBg,
              titleInk: titleInk,
              mutedInk: mutedInk,
              accent: accent,
              onTap: () => setState(() => _prepTime = 'medium'),
            ),
            _WizardOptionCard(
              title: 'Đầu tư công sức (> 60 phút)',
              icon: AppIcons.flame,
              selected: _prepTime == 'elaborate',
              cardBg: cardBg,
              titleInk: titleInk,
              mutedInk: mutedInk,
              accent: accent,
              onTap: () => setState(() => _prepTime = 'elaborate'),
            ),
          ],
        );
      case 4:
        return Column(
          children: [
            _WizardOptionCard(
              title: 'Tiết kiệm, gọn nhẹ',
              subtitle:
                  '• Phù hợp cho bữa ăn nhanh, chi phí thấp.\n• Nguyên liệu đơn giản, dễ nấu.',
              selected: _budgetTier == 'budget',
              cardBg: cardBg,
              titleInk: titleInk,
              mutedInk: mutedInk,
              accent: accent,
              onTap: () => setState(() => _budgetTier = 'budget'),
            ),
            _WizardOptionCard(
              title: 'Phổ thông, cân bằng',
              subtitle:
                  '• Phù hợp cho bữa ăn cân bằng dinh dưỡng nhưng không quá đắt đỏ.\n• Nguyên liệu đa dạng, cân bằng hơn.',
              selected: _budgetTier == 'standard',
              cardBg: cardBg,
              titleInk: titleInk,
              mutedInk: mutedInk,
              accent: accent,
              onTap: () => setState(() => _budgetTier = 'standard'),
            ),
            _WizardOptionCard(
              title: 'Chất lượng cao, đa dạng',
              subtitle:
                  '• Ưu tiên chất lượng nguyên liệu đặt lên hàng đầu.\n• Nguyên liệu cao cấp, chế biến cầu kỳ hơn.',
              selected: _budgetTier == 'premium',
              cardBg: cardBg,
              titleInk: titleInk,
              mutedInk: mutedInk,
              accent: accent,
              onTap: () => setState(() => _budgetTier = 'premium'),
            ),
          ],
        );
      case 5:
        const allergyItems = [
          'Trứng',
          'Gluten',
          'Lactose',
          'Nấm',
          'Đậu phộng',
          'Hải sản',
          'Đậu nành',
        ];
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final item in allergyItems)
              FilterChip(
                label: Text('+ $item'),
                selected: _allergies.contains(item),
                selectedColor: accent.withValues(alpha: 0.22),
                checkmarkColor: accent,
                backgroundColor: cardBg,
                labelStyle: TextStyle(
                  color: _allergies.contains(item) ? accent : titleInk,
                  fontWeight: FontWeight.w600,
                ),
                side: BorderSide(
                  color: _allergies.contains(item)
                      ? accent
                      : (isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : Colors.black.withValues(alpha: 0.1)),
                ),
                onSelected: (sel) => setState(() {
                  if (sel) {
                    _allergies.add(item);
                  } else {
                    _allergies.remove(item);
                  }
                }),
              ),
          ],
        );
      case 6:
        const proteins = [
          'Thịt bò',
          'Thịt heo',
          'Thịt gà',
          'Hải sản',
          'Cá',
          'Trứng',
          'Sữa',
          'Đậu và hạt',
          'Thịt dê và cừu',
        ];
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final item in proteins)
              FilterChip(
                label: Text('+ $item'),
                selected: _preferredProteins.contains(item),
                selectedColor: accent.withValues(alpha: 0.22),
                checkmarkColor: accent,
                backgroundColor: cardBg,
                labelStyle: TextStyle(
                  color: _preferredProteins.contains(item) ? accent : titleInk,
                  fontWeight: FontWeight.w600,
                ),
                side: BorderSide(
                  color: _preferredProteins.contains(item)
                      ? accent
                      : (isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : Colors.black.withValues(alpha: 0.1)),
                ),
                onSelected: (sel) => setState(() {
                  if (sel) {
                    _preferredProteins.add(item);
                  } else {
                    _preferredProteins.remove(item);
                  }
                }),
              ),
          ],
        );
      case 7:
        const mealRows = [
          (MealType.breakfast, 'Bữa sáng', AppIcons.coffee),
          (MealType.lunch, 'Bữa trưa', AppIcons.bowlFood),
          (MealType.dinner, 'Bữa tối', AppIcons.cookingPot),
          (MealType.snack, 'Bữa phụ', AppIcons.cookie),
        ];
        return Column(
          children: [
            for (final row in mealRows)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: _selectedMeals.contains(row.$1)
                        ? accent
                        : (isDark
                              ? Colors.white.withValues(alpha: 0.10)
                              : Colors.black.withValues(alpha: 0.08)),
                    width: _selectedMeals.contains(row.$1) ? 1.6 : 1,
                  ),
                ),
                child: CheckboxListTile(
                  value: _selectedMeals.contains(row.$1),
                  activeColor: accent,
                  secondary: Icon(row.$3, color: accent),
                  title: Text(
                    row.$2,
                    style: TextStyle(
                      color: titleInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onChanged: (checked) => setState(() {
                    if (checked == true) {
                      _selectedMeals.add(row.$1);
                    } else if (_selectedMeals.length > 1) {
                      _selectedMeals.remove(row.$1);
                    }
                  }),
                ),
              ),
          ],
        );
      case 8:
        return Container(
          margin: const EdgeInsets.only(top: 32),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.10)
                  : Colors.black.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: _daysCount > 1
                    ? () => setState(() => _daysCount--)
                    : null,
                style: IconButton.styleFrom(
                  backgroundColor: accent.withValues(alpha: 0.15),
                ),
                icon: Icon(AppIcons.circleMinus, color: accent),
              ),
              Expanded(
                child: Text(
                  '$_daysCount Ngày',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: titleInk,
                  ),
                ),
              ),
              IconButton(
                onPressed: _daysCount < 7
                    ? () => setState(() => _daysCount++)
                    : null,
                style: IconButton.styleFrom(
                  backgroundColor: accent.withValues(alpha: 0.15),
                ),
                icon: Icon(AppIcons.plus, color: accent),
              ),
            ],
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _WizardOptionCard extends StatelessWidget {
  const _WizardOptionCard({
    required this.title,
    this.subtitle,
    this.icon,
    required this.selected,
    required this.cardBg,
    required this.titleInk,
    required this.mutedInk,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool selected;
  final Color cardBg;
  final Color titleInk;
  final Color mutedInk;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: selected ? accent.withValues(alpha: 0.14) : cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? accent : mutedInk.withValues(alpha: 0.18),
          width: selected ? 1.8 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 22, color: selected ? accent : titleInk),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: titleInk,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.4,
                          color: mutedInk,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CookingProgressView extends StatelessWidget {
  const _CookingProgressView({
    required this.bg,
    required this.titleInk,
    required this.mutedInk,
    required this.accent,
    required this.progress,
    required this.daysCount,
    required this.onCancel,
  });

  final Color bg;
  final Color titleInk;
  final Color mutedInk;
  final Color accent;
  final double progress;
  final int daysCount;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final p1 = (progress / 0.35).clamp(0.0, 1.0);
    final p2 = ((progress - 0.30) / 0.35).clamp(0.0, 1.0);
    final p3 = ((progress - 0.60) / 0.40).clamp(0.0, 1.0);

    Widget stepBar(String label, double value) => Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: titleInk,
                  ),
                ),
              ),
              SizedBox(
                width: 20,
                height: 20,
                child: value >= 1.0
                    ? Icon(AppIcons.circleCheck, color: accent, size: 20)
                    : CircularProgressIndicator(
                        value: value > 0 ? value : null,
                        strokeWidth: 2.2,
                        color: accent,
                      ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 10,
              backgroundColor: mutedInk.withValues(alpha: 0.16),
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            onPressed: onCancel,
            icon: Icon(AppIcons.x, color: titleInk),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(AppIcons.cookingPot, size: 46, color: accent),
            ),
            const SizedBox(height: 22),
            Text(
              'Để HealthMate "cook"',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: titleInk,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Chờ xíu thôi, HealthMate đang chọn món hợp gu bạn nhất đó!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, color: mutedInk),
            ),
            const SizedBox(height: 36),
            stepBar('Phân tích thói quen ăn uống', p1),
            stepBar('Loại bỏ thực phẩm không phù hợp', p2),
            stepBar('Tạo thực đơn $daysCount ngày theo yêu cầu', p3),
          ],
        ),
      ),
    );
  }
}
