import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_feature_visuals.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/local_date_key.dart';
import '../../../core/widgets/confirmed_save.dart';
import '../../../core/widgets/feature_icon_badge.dart';
import '../../../core/widgets/feature_page.dart';
import '../../../shared/providers/local_clock_provider.dart';
import '../../../shared/providers/theme_mode_provider.dart';
import '../../auth/models/account_action_failure.dart';
import '../../auth/models/auth_failure.dart';
import '../../auth/presentation/account_security_dialogs.dart';
import '../../auth/providers/auth_providers.dart';
import '../../data_export/presentation/journal_export_dialog.dart';
import '../../journal/presentation/journal_nutrition_overview.dart';
import '../../nutrition_targets/models/nutrition_target.dart';
import '../../nutrition_targets/presentation/nutrition_target_form.dart';
import '../../nutrition_targets/providers/nutrition_target_providers.dart';
import '../../premium/providers/premium_providers.dart';
import '../models/body_metric.dart';
import '../models/health_goal.dart';
import '../models/profile_appearance.dart';
import '../models/profile_failure.dart';
import '../models/user_profile.dart';
import '../providers/profile_providers.dart';
import 'profile_form_dialog.dart';
import 'profile_identity_dialog.dart';
import 'profile_stats_screens.dart';

BoxDecoration _modernCardDecoration(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return BoxDecoration(
    color: isDark ? const Color(0xFF1B1F2C) : Colors.white,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(
      color: isDark ? const Color(0xFF292E40) : const Color(0xFFE6EAF2),
    ),
    boxShadow: isDark
        ? null
        : [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
  );
}

/// Large outer rounded container that groups related profile items into one
/// clear visual section, where every child item sits in its own inner rounded box.
class _ProfileSectionGroup extends StatelessWidget {
  const _ProfileSectionGroup({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final shellBg = isDark ? const Color(0xFF12151F) : const Color(0xFFECEFF6);
    final shellBorder = isDark
        ? const Color(0xFF232838)
        : const Color(0xFFE0E4EE);
    final headerInk = isDark
        ? const Color(0xFFA7B0C2)
        : const Color(0xFF4B5563);

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      decoration: BoxDecoration(
        color: shellBg,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 11),
            child: Row(
              children: [
                Icon(icon, size: 15, color: headerInk),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    title.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.85,
                      color: headerInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 9),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _ModernMenuTile extends StatelessWidget {
  const _ModernMenuTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    required this.onTap,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final titleInk = isDark ? const Color(0xFFF5F6FA) : const Color(0xFF111318);
    final mutedInk = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
    final hideLeading = MediaQuery.textScalerOf(context).scale(1) > 1.5;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1B1F2C) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF292E40) : const Color(0xFFE6EAF2),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 3,
          ),
          leading: hideLeading ? null : leading,
          title: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontSize: 14.8,
              fontWeight: FontWeight.w600,
              color: titleInk,
            ),
          ),
          subtitle: subtitle == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 12.5,
                      color: mutedInk,
                      height: 1.35,
                    ),
                  ),
                ),
          trailing: Icon(AppIcons.chevronRight, size: 17, color: mutedInk),
          onTap: onTap,
        ),
      ),
    );
  }
}

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  String? _pageUid;
  final _cursors = <BodyMetricCursor?>[null];
  int _page = 0;
  final _profileAnchor = GlobalKey();
  final _accountAnchor = GlobalKey();

  void _jumpTo(GlobalKey key) {
    final target = key.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 250),
      alignment: .05,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!TickerMode.valuesOf(context).enabled) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final canvasBg = isDark ? const Color(0xFF0D0F14) : const Color(0xFFF6F7FB);
    final pillBg = isDark ? const Color(0xFF1A1E29) : Colors.white;
    final pillBorder = isDark
        ? const Color(0xFF282D3D)
        : const Color(0xFFE5E8F0);
    final titleInk = isDark ? const Color(0xFFF5F6FA) : const Color(0xFF111318);
    final mutedInk = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);

    final selectedMode = ref.watch(themeModeProvider);
    final user = ref.watch(authSessionProvider).value;
    final authAction = ref.watch(authControllerProvider);
    final accountAction = ref.watch(accountSecurityControllerProvider);
    final profileAction = ref.watch(profileControllerProvider);
    final profileState = ref.watch(userProfileProvider);
    if (_pageUid != user?.uid) {
      _pageUid = user?.uid;
      _cursors.clear();
      _cursors.add(null);
      _page = 0;
    }
    final pageCursor = _cursors[_page];
    final pageState = ref.watch(bodyMetricPageProvider(pageCursor));
    final metricState = pageState.whenData((page) => page.metrics);
    final today = localDateOnly(ref.watch(localClockProvider));
    final latest = ref.watch(latestBodyMetricProvider(today));
    final targetAsync = ref.watch(nutritionTargetProvider(localDateKey(today)));
    final profile =
        !profileState.isLoading &&
            !profileState.hasError &&
            !ref.watch(authSessionProvider).isLoading &&
            !ref.watch(authSessionProvider).hasError &&
            profileState.value?.uid == user?.uid
        ? profileState.value
        : null;
    final metrics = !metricState.isLoading && !metricState.hasError
        ? metricState.value ?? const <BodyMetric>[]
        : const <BodyMetric>[];
    final canEdit = profile != null && !profileAction.isLoading;

    final displayName =
        (profile?.displayName.trim().isNotEmpty == true
                ? profile!.displayName
                : user?.email?.split('@').first) ??
            'Người dùng';
    final initialLetter = displayName.trim().isEmpty
        ? 'H'
        : displayName.trim().characters.first.toUpperCase();
    final joinedDate = profile?.createdAt;
    final latestMetric = latest.value?.isNotEmpty == true
        ? latest.value!.first
        : (metrics.isNotEmpty ? metrics.first : null);
    final initialMetric = metrics.isNotEmpty ? metrics.last : latestMetric;
    int? ageYears;
    if (profile?.birthDate != null) {
      final bd = profile!.birthDate!;
      var years = today.year - bd.year;
      if (today.month < bd.month ||
          (today.month == bd.month && today.day < bd.day)) {
        years--;
      }
      ageYears = years >= 0 ? years : null;
    }
    final numFmt = NumberFormat('0.#', 'vi');
    final accent = JournalMacroColors.energy(theme.brightness);

    void openPage(Widget screen) {
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => screen),
      );
    }

    final page = ColoredBox(
      color: profile?.appearance.background == null
          ? canvasBg
          : Colors.transparent,
      child: FeaturePage(
        contentPadding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
        titleStyle: theme.textTheme.headlineSmall?.copyWith(
          fontSize: 23,
          fontWeight: FontWeight.w800,
          color: titleInk,
          letterSpacing: -0.5,
        ),
        headerAction: IconButton(
          tooltip: 'Tài khoản và cài đặt',
          style: IconButton.styleFrom(
            backgroundColor: isDark
                ? const Color(0xFF1F2330)
                : const Color(0xFFEAECEF),
            foregroundColor: titleInk,
            minimumSize: const Size(40, 40),
            fixedSize: const Size(40, 40),
            padding: EdgeInsets.zero,
            shape: const CircleBorder(),
          ),
          icon: const Icon(AppIcons.settings2, size: 19),
          onPressed: () => _jumpTo(_accountAnchor),
        ),
        title: 'Hồ sơ cá nhân',
        subtitle: '',
        children: [
          // 1. Centered Avatar + Name + Join date (Batch 1 Image 1)
          Column(
            children: [
              GestureDetector(
                onTap: !canEdit
                    ? null
                    : () => _editIdentity(context, ref, profile),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDark
                            ? const Color(0xFF1B1F2C)
                            : const Color(0xFFE9ECF4),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.16)
                              : Colors.black.withValues(alpha: 0.08),
                          width: 2,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: profile?.appearance.avatar != null
                          ? Image.memory(
                              profile!.appearance.avatar!.bytes,
                              fit: BoxFit.cover,
                            )
                          : Center(
                              child: Text(
                                initialLetter,
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: titleInk,
                                ),
                              ),
                            ),
                    ),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF282D3D)
                              : Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: pillBorder, width: 1.5),
                        ),
                        child: Icon(AppIcons.plus, size: 15, color: titleInk),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                displayName,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 21,
                  color: titleInk,
                ),
              ),
              if (joinedDate != null) ...[
                const SizedBox(height: 3),
                Text(
                  'Đã tham gia từ ${DateFormat('dd/MM/yyyy').format(joinedDate)}',
                  style: theme.textTheme.bodySmall?.copyWith(color: mutedInk),
                ),
              ],
            ],
          ),
          if (profileAction.isLoading) ...[
            const SizedBox(height: 12),
            const ClipRRect(
              borderRadius: BorderRadius.all(Radius.circular(999)),
              child: LinearProgressIndicator(),
            ),
          ],
          if (profileAction.error case final ProfileFailure error) ...[
            const SizedBox(height: 12),
            _InlineError(
              message: error.message,
              onDismiss: () =>
                  ref.read(profileControllerProvider.notifier).clearError(),
            ),
          ],
          const SizedBox(height: 18),

          // 2. Warm Gold Premium Banner (Batch 1 Image 1)
          Container(
            key: const ValueKey('open-premium'),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFFF5D6), Color(0xFFFDE68A)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ref.watch(premiumDemoEnabledProvider)
                            ? 'Trải nghiệm toàn bộ tính năng Premium'
                            : 'Nâng cấp HealthMate Premium',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: const Color(0xFF1F1600),
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 10),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFF59E0B),
                          foregroundColor: const Color(0xFF1F1600),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 8,
                          ),
                          minimumSize: const Size(0, 36),
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () => context.push(AppRoutes.premium),
                        child: const Text(
                          'Trải nghiệm ngay',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    AppIcons.crown,
                    size: 30,
                    color: Color(0xFFD97706),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. 3-Column Body Stats Strip: Tuổi | Chiều cao | Cân nặng
          Container(
            key: _profileAnchor,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
            decoration: _modernCardDecoration(context),
            child: Row(
              children: [
                _BodyStatCell(
                  icon: AppIcons.calendar,
                  text: ageYears == null ? '— tuổi' : '$ageYears tuổi',
                  titleInk: titleInk,
                  mutedInk: mutedInk,
                ),
                Container(width: 1, height: 22, color: pillBorder),
                _BodyStatCell(
                  icon: AppIcons.ruler,
                  text: profile?.heightCm == null
                      ? '— cm'
                      : '${numFmt.format(profile!.heightCm!)} cm',
                  titleInk: titleInk,
                  mutedInk: mutedInk,
                ),
                Container(width: 1, height: 22, color: pillBorder),
                _BodyStatCell(
                  icon: AppIcons.weight,
                  text: latestMetric == null
                      ? '— kg'
                      : '${numFmt.format(latestMetric.weightKg)} kg',
                  titleInk: titleInk,
                  mutedInk: mutedInk,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 4. Two Action Pills: Chỉ số sức khỏe | Hồ sơ thể chất
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: FilledButton.tonal(
                    key: const ValueKey('open-weight-stats'),
                    style: FilledButton.styleFrom(
                      backgroundColor: pillBg,
                      foregroundColor: accent,
                      side: BorderSide(color: pillBorder),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () => openPage(const ProfileWeightStatsScreen()),
                    child: const Text(
                      'Chỉ số sức khỏe',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: FilledButton.tonal(
                    key: const ValueKey('edit-profile'),
                    style: FilledButton.styleFrom(
                      backgroundColor: pillBg,
                      foregroundColor: accent,
                      side: BorderSide(color: pillBorder),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: !canEdit
                        ? null
                        : () => _editProfile(context, ref, profile),
                    child: const Text(
                      'Hồ sơ thể chất',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),

          // 5. Hành trình của bạn > (Real weight & goal progress, neutral card)
          _SectionTitleLink(
            title: 'Hành trình của bạn',
            onTap: () => openPage(const ProfileWeightStatsScreen()),
          ),
          const SizedBox(height: 10),
          _ProfileJourneyCard(
            goal: profile?.healthGoal,
            startWeight: initialMetric?.weightKg,
            currentWeight: latestMetric?.weightKg,
            targetWeight: profile?.targetWeightKg,
            onTap: () => openPage(const ProfileWeightStatsScreen()),
          ),
          const SizedBox(height: 22),

          // 6. Mục tiêu dinh dưỡng & đa lượng (Real NutritionTarget ring)
          Text(
            'Mục tiêu dinh dưỡng & đa lượng',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: titleInk,
            ),
          ),
          const SizedBox(height: 10),
          _ProfileTargetRingCard(
            target: targetAsync.value,
            onCustomize: () =>
                openNutritionTargetForm(context, ref, targetAsync.value),
          ),
          const SizedBox(height: 22),

          // 7. 4 Circular Stat Shortcuts: Dinh dưỡng | Tập luyện | Số bước | Cân nặng
          Row(
            children: [
              _ProfileStatShortcut(
                label: 'Dinh dưỡng',
                gradient: const [Color(0xFFFFF7CC), Color(0xFFFDE08D)],
                shadowColor: const Color(0xFF4A2E05),
                illustration: const _SaladBowlIcon(),
                onTap: () => openPage(const ProfileNutritionReportScreen()),
              ),
              _ProfileStatShortcut(
                label: 'Tập luyện',
                gradient: const [Color(0xFFFFE4EC), Color(0xFFF9C5D5)],
                shadowColor: const Color(0xFF3A1230),
                illustration: const _DiagonalDumbbellIcon(),
                onTap: () => openPage(const ProfileActivityStatsScreen()),
              ),
              _ProfileStatShortcut(
                label: 'Số bước',
                gradient: const [Color(0xFFDCFFE8), Color(0xFFA7F3C9)],
                shadowColor: const Color(0xFF14103B),
                illustration: const _RunningShoeIcon(),
                onTap: () => openPage(const ProfileStepsStatsScreen()),
              ),
              _ProfileStatShortcut(
                label: 'Cân nặng',
                gradient: const [Color(0xFFE0F4FF), Color(0xFFB5E2FA)],
                shadowColor: const Color(0xFF112240),
                illustration: const _BathroomScaleIcon(),
                onTap: () => openPage(const ProfileWeightStatsScreen()),
              ),
            ],
          ),

          // 8. Tiện ích & Hỗ trợ (Cleaned up — only genuinely useful items)
          _ProfileSectionGroup(
            title: 'Tiện ích & Hỗ trợ',
            icon: AppIcons.activity,
            children: [
              _ModernMenuTile(
                key: const ValueKey('open-wellness'),
                leading: const FeatureIconBadge(AppFeatureVisual.wellness),
                title: 'Thói quen & kế hoạch',
                subtitle: 'Nhắc bữa · Thực đơn · Giấc ngủ · Dưỡng chất',
                onTap: () => context.push(AppRoutes.wellness),
              ),
              _ModernMenuTile(
                key: const ValueKey('open-food-library'),
                leading: const FeatureIconBadge(AppFeatureVisual.nutrition),
                title: 'Thư viện món của tôi',
                subtitle: 'Món cá nhân và khẩu phần đã tạo',
                onTap: () => context.push(AppRoutes.foodLibrary),
              ),
              _ModernMenuTile(
                key: const ValueKey('open-journal-export'),
                leading: const FeatureIconBadge(AppFeatureVisual.report),
                title: 'Xuất nhật ký CSV',
                subtitle: 'Chọn khoảng ngày và lưu tệp riêng tư',
                onTap: () => showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => const AccountBoundDialog(
                    child: JournalExportDialog(),
                  ),
                ),
              ),
              _ModernMenuTile(
                key: const ValueKey('open-support'),
                leading: const FeatureIconBadge(AppFeatureVisual.support),
                title: 'Trung tâm hỗ trợ',
                subtitle: 'Báo lỗi & gửi góp ý cho HealthMate',
                onTap: () => context.push(AppRoutes.support),
              ),
            ],
          ),

          // 9. Giao diện & Tài khoản
          _ProfileSectionGroup(
            title: 'Cài đặt & Tài khoản',
            icon: AppIcons.userRoundCog,
            children: [
              Container(
                decoration: _modernCardDecoration(context),
                padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(AppIcons.sun, size: 18, color: titleInk),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Giao diện',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: titleInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final option in const [
                          (
                            mode: ThemeMode.system,
                            label: 'Thiết bị',
                            icon: AppIcons.smartphone,
                          ),
                          (
                            mode: ThemeMode.light,
                            label: 'Sáng',
                            icon: AppIcons.sun,
                          ),
                          (
                            mode: ThemeMode.dark,
                            label: 'Tối',
                            icon: AppIcons.moon,
                          ),
                        ])
                          ChoiceChip(
                            showCheckmark: false,
                            avatar: Icon(
                              option.icon,
                              size: 16,
                              color: selectedMode == option.mode
                                  ? (isDark ? Colors.black : Colors.white)
                                  : mutedInk,
                            ),
                            label: Text(option.label),
                            selected: selectedMode == option.mode,
                            backgroundColor: isDark
                                ? const Color(0xFF252A3B)
                                : const Color(0xFFF3F5FA),
                            selectedColor: titleInk,
                            side: BorderSide.none,
                            shape: const StadiumBorder(),
                            labelStyle: TextStyle(
                              color: selectedMode == option.mode
                                  ? (isDark ? Colors.black : Colors.white)
                                  : titleInk,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                            onSelected: (_) async {
                              try {
                                await ref
                                    .read(themeModeProvider.notifier)
                                    .setMode(option.mode);
                              } catch (_) {
                                if (context.mounted) {
                                  _showSaved(
                                    context,
                                    'Chưa thể lưu lựa chọn giao diện.',
                                  );
                                }
                              }
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              _AccountCard(
                key: _accountAnchor,
                email: user?.email,
                emailVerified: user?.emailVerified == true,
                providerIds: user?.providerIds ?? const [],
                canChangePassword: user?.hasPassword == true,
                authAction: authAction,
                accountAction: accountAction,
                onSignOut: () =>
                    ref.read(authControllerProvider.notifier).signOut(),
                onChangePassword: () => _changePassword(context, ref),
                onDeleteAccount: () => _deleteAccount(context, ref),
              ),
            ],
          ),
        ],
      ),
    );

    final background = profile?.appearance.background;
    if (background == null) return page;
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          child: Image.memory(
            background.bytes,
            key: const ValueKey('profile-background-image'),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
        ColoredBox(
          color: theme.scaffoldBackgroundColor.withValues(
            alpha: theme.brightness == Brightness.dark ? .84 : .92,
          ),
        ),
        page,
      ],
    );
  }

  Future<void> _changePassword(BuildContext context, WidgetRef ref) async {
    ref.read(accountSecurityControllerProvider.notifier).clearError();
    final request = await showChangePasswordDialog(context);
    if (request == null || !context.mounted) return;
    final changed = await ref
        .read(accountSecurityControllerProvider.notifier)
        .changePassword(
          currentPassword: request.currentPassword,
          newPassword: request.newPassword,
        );
    if (changed && context.mounted) {
      _showSaved(context, 'Đã đổi mật khẩu.');
    }
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    ref.read(accountSecurityControllerProvider.notifier).clearError();
    final password = await showDeleteAccountDialog(
      context,
      requirePassword:
          ref.read(authSessionProvider).value?.hasPassword != false,
    );
    if (password == null || !context.mounted) return;
    await ref
        .read(accountSecurityControllerProvider.notifier)
        .deleteAccount(password);
  }

  Future<void> _editProfile(
    BuildContext context,
    WidgetRef ref,
    UserProfile profile,
  ) async {
    final uid = ref.read(authSessionProvider).value?.uid;
    if (uid == null || uid != profile.uid) return;
    final saved = await showDialog<UserProfileDraft>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AccountBoundDialog(
        child: ProfileFormDialog(
          profile: profile,
          onSave: (draft) async {
            if (ref.read(authSessionProvider).value?.uid != uid) return false;
            return ref
                .read(profileControllerProvider.notifier)
                .updateProfile(draft);
          },
        ),
      ),
    );
    if (saved != null &&
        context.mounted &&
        ref.read(authSessionProvider).value?.uid == uid) {
      _showSaved(context, 'Đã cập nhật hồ sơ.');
    }
  }

  Future<void> _editIdentity(
    BuildContext context,
    WidgetRef ref,
    UserProfile profile,
  ) async {
    final uid = ref.read(authSessionProvider).value?.uid;
    if (uid == null || uid != profile.uid) return;
    final result = await showDialog<ProfileIdentityDraft>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AccountBoundDialog(
        child: ProfileIdentityDialog(
          profile: profile,
          onSave: (draft) async {
            if (ref.read(authSessionProvider).value?.uid != uid) return false;
            return ref
                .read(profileControllerProvider.notifier)
                .updateIdentity(draft);
          },
        ),
      ),
    );
    if (result != null &&
        context.mounted &&
        ref.read(authSessionProvider).value?.uid == uid) {
      _showSaved(context, 'Đã cập nhật tên và ảnh hồ sơ.');
    }
  }

  void _showSaved(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    super.key,
    required this.email,
    required this.emailVerified,
    required this.providerIds,
    required this.canChangePassword,
    required this.authAction,
    required this.accountAction,
    required this.onSignOut,
    required this.onChangePassword,
    required this.onDeleteAccount,
  });

  final String? email;
  final bool emailVerified;
  final List<String> providerIds;
  final bool canChangePassword;
  final AsyncValue<void> authAction;
  final AsyncValue<void> accountAction;
  final VoidCallback onSignOut;
  final VoidCallback onChangePassword;
  final VoidCallback onDeleteAccount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final titleInk = isDark ? const Color(0xFFF5F6FA) : const Color(0xFF111318);
    final mutedInk = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
    final borderCol = isDark
        ? const Color(0xFF282D3D)
        : const Color(0xFFE5E8F0);
    final busy = authAction.isLoading || accountAction.isLoading;
    final error = accountAction.error ?? authAction.error;

    return Container(
      decoration: _modernCardDecoration(context),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(AppIcons.userRoundCog, size: 20, color: titleInk),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Tài khoản của bạn',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: titleInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E2230) : const Color(0xFFF7F8FC),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  email ?? 'Tài khoản đã đăng nhập',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: titleInk,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      emailVerified
                          ? AppIcons.circleCheck
                          : AppIcons.circleAlert,
                      size: 16,
                      color: emailVerified
                          ? const Color(0xFF10B981)
                          : const Color(0xFFF59E0B),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        emailVerified
                            ? 'Email đã xác minh'
                            : 'Email chưa xác minh',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: mutedInk,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                if (providerIds.contains('password') ||
                    providerIds.contains('google.com')) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Cách đăng nhập: ${[if (providerIds.contains('password')) 'Email và mật khẩu', if (providerIds.contains('google.com')) 'Google'].join(' · ')}',
                    style: theme.textTheme.bodySmall?.copyWith(color: mutedInk),
                  ),
                ],
                if (!canChangePassword &&
                    providerIds.contains('google.com')) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Bạn đăng nhập bằng Google. Quản lý mật khẩu trong tài khoản Google của bạn.',
                    style: theme.textTheme.bodySmall?.copyWith(color: mutedInk),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (canChangePassword) ...[
            OutlinedButton.icon(
              key: const ValueKey('change-password'),
              onPressed: busy ? null : onChangePassword,
              style: OutlinedButton.styleFrom(
                foregroundColor: titleInk,
                side: BorderSide(color: borderCol),
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(AppIcons.keyRound, size: 18),
              label: const Text(
                'Đổi mật khẩu',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            key: const ValueKey('sign-out'),
            onPressed: busy ? null : onSignOut,
            style: OutlinedButton.styleFrom(
              foregroundColor: titleInk,
              side: BorderSide(color: borderCol),
              minimumSize: const Size.fromHeight(46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(AppIcons.logOut, size: 18),
            label: Text(
              authAction.isLoading ? 'Đang đăng xuất…' : 'Đăng xuất',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 6),
          TextButton.icon(
            key: const ValueKey('delete-account'),
            onPressed: busy ? null : onDeleteAccount,
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
              minimumSize: const Size.fromHeight(42),
            ),
            icon: const Icon(AppIcons.trash2, size: 17),
            label: Text(
              accountAction.isLoading
                  ? 'Đang xử lý tài khoản…'
                  : 'Xóa tài khoản và dữ liệu',
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Semantics(
              liveRegion: true,
              child: Text(switch (error) {
                AuthFailure failure => failure.message,
                AccountActionFailure failure => failure.message,
                _ => 'Chưa thể hoàn tất thao tác. Vui lòng thử lại.',
              }, style: TextStyle(color: theme.colorScheme.error)),
            ),
          ],
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.errorContainer,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            const Icon(AppIcons.circleAlert),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(message)),
            IconButton(
              onPressed: onDismiss,
              tooltip: 'Đóng thông báo',
              icon: const Icon(AppIcons.x),
            ),
          ],
        ),
      ),
    );
  }
}


// ============================================================================
// REDESIGNED PROFILE CARDS (Neutral background, real backend data)
// ============================================================================

class _BodyStatCell extends StatelessWidget {
  const _BodyStatCell({
    required this.icon,
    required this.text,
    required this.titleInk,
    required this.mutedInk,
  });

  final IconData icon;
  final String text;
  final Color titleInk, mutedInk;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: mutedInk),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: titleInk,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitleLink extends StatelessWidget {
  const _SectionTitleLink({required this.title, required this.onTap});
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ),
            Icon(
              AppIcons.chevronRight,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileJourneyCard extends StatelessWidget {
  const _ProfileJourneyCard({
    required this.goal,
    required this.startWeight,
    required this.currentWeight,
    required this.targetWeight,
    required this.onTap,
  });

  final HealthGoal? goal;
  final double? startWeight, currentWeight, targetWeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = JournalMacroColors.energy(theme.brightness);
    final numFmt = NumberFormat('0.#', 'vi');

    double progress = 0.0;
    if (startWeight != null && currentWeight != null && targetWeight != null) {
      final totalSpan = (targetWeight! - startWeight!).abs();
      if (totalSpan > 0.01) {
        final moved = (currentWeight! - startWeight!).abs();
        progress = (moved / totalSpan).clamp(0.0, 1.0);
      } else {
        progress = 1.0;
      }
    }

    final headline = switch (goal) {
      HealthGoal.loseWeight => 'Tiếp tục hướng tới mục tiêu giảm cân!',
      HealthGoal.gainWeightOrMuscle => 'Đang tiến gần mục tiêu tăng cân!',
      HealthGoal.gainMuscle => 'Tiếp tục xây dựng cơ bắp đều đặn!',
      HealthGoal.maintainWeight => 'Bạn đang duy trì cân nặng rất tốt!',
      HealthGoal.healthierHabits => 'Duy trì thói quen sống khỏe mỗi ngày!',
      null => 'Cập nhật mục tiêu sức khỏe của bạn',
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
          decoration: _modernCardDecoration(context),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(AppIcons.sparklesFill, size: 25, color: accent),
              ),
              const SizedBox(height: 12),
              Text(
                headline,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Cập nhật lại cân nặng để xem tiến trình',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress > 0 ? progress : 0.04,
                  minHeight: 8,
                  color: accent,
                  backgroundColor: isDark
                      ? const Color(0xFF252A3B)
                      : const Color(0xFFEAECEF),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      currentWeight == null
                          ? 'Chưa ghi'
                          : '${numFmt.format(currentWeight)} kg',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      targetWeight == null
                          ? 'Mục tiêu —'
                          : '${numFmt.format(targetWeight)} kg',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileTargetRingCard extends StatelessWidget {
  const _ProfileTargetRingCard({
    required this.target,
    required this.onCustomize,
  });

  final NutritionTarget? target;
  final VoidCallback onCustomize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final b = theme.brightness;
    final kcal = target?.kcalTarget;
    final pG = target?.proteinGTarget ?? (kcal != null ? kcal * 0.2 / 4 : 0.0);
    final cG = target?.carbsGTarget ?? (kcal != null ? kcal * 0.5 / 4 : 0.0);
    final fG = target?.fatGTarget ?? (kcal != null ? kcal * 0.3 / 9 : 0.0);
    final totalMacroKcal = pG * 4 + cG * 4 + fG * 9;
    final pPct = totalMacroKcal > 0 ? (pG * 4 / totalMacroKcal * 100).round() : 0;
    final cPct = totalMacroKcal > 0 ? (cG * 4 / totalMacroKcal * 100).round() : 0;
    final fPct = totalMacroKcal > 0 ? math.max(0, 100 - pPct - cPct) : 0;
    final numFmt = NumberFormat('#,##0', 'vi');

    Widget macroLine(
      IconData icon,
      Color color,
      String label,
      int pct,
      double grams,
    ) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            kcal == null ? '—' : '$pct% (${grams.round()} g)',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _modernCardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 100,
                height: 100,
                child: CustomPaint(
                  painter: _ProfileMacroRingPainter(
                    proteinShare: totalMacroKcal > 0 ? pG * 4 / totalMacroKcal : 0,
                    carbsShare: totalMacroKcal > 0 ? cG * 4 / totalMacroKcal : 0,
                    fatShare: totalMacroKcal > 0 ? fG * 9 / totalMacroKcal : 0,
                    proteinColor: JournalMacroColors.protein(b),
                    carbsColor: JournalMacroColors.carbs(b),
                    fatColor: JournalMacroColors.fat(b),
                    trackColor: isDark
                        ? const Color(0xFF252A3B)
                        : const Color(0xFFEAECEF),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          AppIcons.flameFill,
                          size: 16,
                          color: JournalMacroColors.energy(b),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          kcal == null ? '—' : numFmt.format(kcal.round()),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    macroLine(
                      AppIcons.zapFill,
                      JournalMacroColors.protein(b),
                      'Chất đạm',
                      pPct,
                      pG,
                    ),
                    macroLine(
                      AppIcons.wheatFill,
                      JournalMacroColors.carbs(b),
                      'Đường bột',
                      cPct,
                      cG,
                    ),
                    macroLine(
                      AppIcons.dropFill,
                      JournalMacroColors.fat(b),
                      'Chất béo',
                      fPct,
                      fG,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 44,
            child: FilledButton.tonal(
              style: FilledButton.styleFrom(
                backgroundColor: isDark
                    ? const Color(0xFF252A3B)
                    : const Color(0xFFF0F2F7),
                foregroundColor: theme.colorScheme.onSurface,
                shape: const StadiumBorder(),
              ),
              onPressed: onCustomize,
              child: const Text(
                'Tuỳ chỉnh mục tiêu',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileMacroRingPainter extends CustomPainter {
  const _ProfileMacroRingPainter({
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
    const stroke = 8.0;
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
  bool shouldRepaint(_ProfileMacroRingPainter old) =>
      proteinShare != old.proteinShare ||
      carbsShare != old.carbsShare ||
      fatShare != old.fatShare;
}

class _ProfileStatShortcut extends StatelessWidget {
  const _ProfileStatShortcut({
    required this.label,
    required this.gradient,
    required this.shadowColor,
    required this.illustration,
    required this.onTap,
  });

  final String label;
  final List<Color> gradient;
  final Color shadowColor;
  final Widget illustration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(
            children: [
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: gradient,
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Crisp dark ground shadow directly beneath the object
                    Positioned(
                      bottom: 9,
                      child: CustomPaint(
                        size: const Size(34, 7.5),
                        painter: _IconGroundShadowPainter(
                          color: shadowColor,
                        ),
                      ),
                    ),
                    Transform.translate(
                      offset: const Offset(0, -3),
                      child: SizedBox(width: 35, height: 35, child: illustration),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconGroundShadowPainter extends CustomPainter {
  const _IconGroundShadowPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    // Subtle soft ambient penumbra
    canvas.drawOval(
      rect.inflate(1.2),
      Paint()
        ..color = color.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0),
    );
    // Crisp dark contact oval directly beneath the object
    canvas.drawOval(
      rect,
      Paint()..color = color.withValues(alpha: 0.78),
    );
  }

  @override
  bool shouldRepaint(covariant _IconGroundShadowPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 1. Salad bowl flat-vector icon (Dinh dưỡng)
class _SaladBowlIcon extends StatelessWidget {
  const _SaladBowlIcon();
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _SaladBowlPainter());
}

class _SaladBowlPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Leafy greens mound
    canvas.drawCircle(
      Offset(w * 0.34, h * 0.42),
      w * 0.20,
      Paint()..color = const Color(0xFF4CAF50),
    );
    canvas.drawCircle(
      Offset(w * 0.54, h * 0.36),
      w * 0.22,
      Paint()..color = const Color(0xFF66BB6A),
    );
    canvas.drawCircle(
      Offset(w * 0.70, h * 0.44),
      w * 0.17,
      Paint()..color = const Color(0xFF43A047),
    );

    // Tomato & carrot accents
    canvas.drawCircle(
      Offset(w * 0.42, h * 0.42),
      w * 0.11,
      Paint()..color = const Color(0xFFEF5350),
    );
    canvas.drawCircle(
      Offset(w * 0.62, h * 0.44),
      w * 0.09,
      Paint()..color = const Color(0xFFFFB74D),
    );
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.32),
      w * 0.07,
      Paint()..color = const Color(0xFFFFCA28),
    );

    // Bowl rim
    final rim = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.10, h * 0.49, w * 0.80, h * 0.10),
      Radius.circular(w * 0.05),
    );
    canvas.drawRRect(rim, Paint()..color = const Color(0xFFFB8C00));

    // Bowl body (rounded bottom arc)
    final bowlPath = Path()
      ..moveTo(w * 0.13, h * 0.56)
      ..lineTo(w * 0.87, h * 0.56)
      ..quadraticBezierTo(w * 0.84, h * 0.88, w * 0.50, h * 0.88)
      ..quadraticBezierTo(w * 0.16, h * 0.88, w * 0.13, h * 0.56)
      ..close();
    canvas.drawPath(bowlPath, Paint()..color = const Color(0xFFFFA726));

    // Subtle right shading on bowl
    final shadePath = Path()
      ..moveTo(w * 0.50, h * 0.56)
      ..lineTo(w * 0.87, h * 0.56)
      ..quadraticBezierTo(w * 0.84, h * 0.88, w * 0.50, h * 0.88)
      ..close();
    canvas.drawPath(
      shadePath,
      Paint()..color = const Color(0xFFF57C00).withValues(alpha: 0.45),
    );

    // Base foot
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.34, h * 0.86, w * 0.32, h * 0.07),
        Radius.circular(w * 0.03),
      ),
      Paint()..color = const Color(0xFFE65100),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 2. Diagonal indigo dumbbell flat-vector icon (Tập luyện — matching Image 2)
class _DiagonalDumbbellIcon extends StatelessWidget {
  const _DiagonalDumbbellIcon();
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _DiagonalDumbbellPainter());
}

class _DiagonalDumbbellPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.save();
    canvas.translate(w / 2, h / 2);
    canvas.rotate(-math.pi / 4);

    // Bar shaft (light top, warm gray bottom)
    canvas.drawRect(
      Rect.fromCenter(center: Offset(0, -h * 0.03), width: w * 0.94, height: h * 0.07),
      Paint()..color = const Color(0xFFF3EFEF),
    );
    canvas.drawRect(
      Rect.fromCenter(center: Offset(0, h * 0.03), width: w * 0.94, height: h * 0.07),
      Paint()..color = const Color(0xFFDED3CE),
    );

    void drawPlates(double cx, bool isRight) {
      final innerX = isRight ? cx - w * 0.05 : cx + w * 0.05;
      final outerX = isRight ? cx + w * 0.06 : cx - w * 0.06;
      // Tall inner plate
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(innerX, -h * 0.14),
          width: w * 0.11,
          height: h * 0.28,
        ),
        Paint()..color = const Color(0xFF424283),
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(innerX, h * 0.14),
          width: w * 0.11,
          height: h * 0.28,
        ),
        Paint()..color = const Color(0xFF33336B),
      );
      // Shorter outer plate
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(outerX, -h * 0.10),
          width: w * 0.10,
          height: h * 0.20,
        ),
        Paint()..color = const Color(0xFF353570),
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(outerX, h * 0.10),
          width: w * 0.10,
          height: h * 0.20,
        ),
        Paint()..color = const Color(0xFF242450),
      );
    }

    drawPlates(-w * 0.26, false);
    drawPlates(w * 0.26, true);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 3. Blue running shoe flat-vector icon (Số bước — matching Image 3)
class _RunningShoeIcon extends StatelessWidget {
  const _RunningShoeIcon();
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _RunningShoePainter());
}

class _RunningShoePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Sock collar (light blue)
    final collar = Path()
      ..moveTo(w * 0.40, h * 0.28)
      ..lineTo(w * 0.47, h * 0.12)
      ..lineTo(w * 0.70, h * 0.12)
      ..lineTo(w * 0.61, h * 0.36)
      ..close();
    canvas.drawPath(collar, Paint()..color = const Color(0xFF93C5FD));

    // Main bright blue upper
    final upper = Path()
      ..moveTo(w * 0.18, h * 0.52)
      ..lineTo(w * 0.39, h * 0.22)
      ..lineTo(w * 0.60, h * 0.34)
      ..lineTo(w * 0.68, h * 0.62)
      ..lineTo(w * 0.84, h * 0.78)
      ..lineTo(w * 0.58, h * 0.78)
      ..close();
    canvas.drawPath(upper, Paint()..color = const Color(0xFF0099FF));

    // Toe cap (deep blue)
    final toe = Path()
      ..moveTo(w * 0.64, h * 0.61)
      ..quadraticBezierTo(w * 0.80, h * 0.63, w * 0.84, h * 0.78)
      ..lineTo(w * 0.58, h * 0.78)
      ..close();
    canvas.drawPath(toe, Paint()..color = const Color(0xFF0055FF));

    // Midsole stripe (deep blue)
    final mid = Path()
      ..moveTo(w * 0.16, h * 0.55)
      ..lineTo(w * 0.60, h * 0.78)
      ..lineTo(w * 0.56, h * 0.83)
      ..lineTo(w * 0.13, h * 0.60)
      ..close();
    canvas.drawPath(mid, Paint()..color = const Color(0xFF0055FF));

    // Outer bottom sole (light blue)
    final sole = Path()
      ..moveTo(w * 0.12, h * 0.60)
      ..lineTo(w * 0.58, h * 0.83)
      ..lineTo(w * 0.86, h * 0.83)
      ..quadraticBezierTo(w * 0.88, h * 0.89, w * 0.80, h * 0.90)
      ..lineTo(w * 0.56, h * 0.90)
      ..lineTo(w * 0.10, h * 0.66)
      ..quadraticBezierTo(w * 0.08, h * 0.62, w * 0.12, h * 0.60)
      ..close();
    canvas.drawPath(sole, Paint()..color = const Color(0xFF93C5FD));

    // 3 crisp white laces
    final lacePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = h * 0.055
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.57, h * 0.39), Offset(w * 0.64, h * 0.39), lacePaint);
    canvas.drawLine(Offset(w * 0.59, h * 0.48), Offset(w * 0.66, h * 0.48), lacePaint);
    canvas.drawLine(Offset(w * 0.62, h * 0.57), Offset(w * 0.69, h * 0.57), lacePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 4. Warm amber bathroom scale flat-vector icon (Cân nặng — matching Image 4)
class _BathroomScaleIcon extends StatelessWidget {
  const _BathroomScaleIcon();
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _BathroomScalePainter());
}

class _BathroomScalePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Outer rounded amber body
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.08, h * 0.08, w * 0.84, h * 0.84),
        Radius.circular(w * 0.14),
      ),
      Paint()..color = const Color(0xFFFBAA29),
    );

    // Cream inner platform
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.18, h * 0.25, w * 0.64, h * 0.58),
        Radius.circular(w * 0.06),
      ),
      Paint()..color = const Color(0xFFFFE1AD),
    );

    // Top amber V-bezel framing the dial
    final bezel = Path()
      ..moveTo(w * 0.22, h * 0.24)
      ..lineTo(w * 0.78, h * 0.24)
      ..lineTo(w * 0.67, h * 0.45)
      ..lineTo(w * 0.33, h * 0.45)
      ..close();
    canvas.drawPath(bezel, Paint()..color = const Color(0xFFFBAA29));

    // Arched white dial window
    final dial = Path()
      ..moveTo(w * 0.31, h * 0.26)
      ..quadraticBezierTo(w * 0.50, h * 0.14, w * 0.69, h * 0.26)
      ..lineTo(w * 0.62, h * 0.38)
      ..lineTo(w * 0.38, h * 0.38)
      ..close();
    canvas.drawPath(dial, Paint()..color = const Color(0xFFECEEEF));

    // Dial needle (dark gray) + red center dot
    canvas.drawLine(
      Offset(w * 0.50, h * 0.36),
      Offset(w * 0.50, h * 0.24),
      Paint()
        ..color = const Color(0xFF6B7280)
        ..strokeWidth = w * 0.045
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      Rect.fromCenter(center: Offset(w * 0.50, h * 0.38), width: w * 0.13, height: h * 0.11),
      math.pi,
      math.pi,
      true,
      Paint()..color = const Color(0xFFEF4444),
    );

    // Center vertical bar on platform
    canvas.drawLine(
      Offset(w * 0.50, h * 0.54),
      Offset(w * 0.50, h * 0.76),
      Paint()
        ..color = const Color(0xFF6B7280)
        ..strokeWidth = w * 0.045
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
