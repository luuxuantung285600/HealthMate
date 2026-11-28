import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/config/app_feature_flags.dart';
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
import '../../nutrition_targets/presentation/nutrition_target_card.dart';
import '../../premium/providers/premium_providers.dart';
import '../../weekly_reflection/providers/weekly_reflection_providers.dart';
import '../models/body_metric.dart';
import '../models/profile_appearance.dart';
import '../models/profile_failure.dart';
import '../models/profile_validation.dart';
import '../models/user_profile.dart';
import '../providers/profile_providers.dart';
import 'body_metric_form_dialog.dart';
import 'delete_body_metric_dialog.dart';
import 'personal_overview.dart';
import 'profile_form_dialog.dart';
import 'profile_identity_dialog.dart';
import 'weight_chart.dart';

BoxDecoration _modernCardDecoration(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return BoxDecoration(
    color: isDark ? const Color(0xFF161922) : Colors.white,
    borderRadius: BorderRadius.circular(22),
    border: Border.all(
      color: isDark ? const Color(0xFF242836) : const Color(0xFFE9ECF2),
    ),
    boxShadow: isDark
        ? null
        : [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.035),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
  );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
          color: isDark ? const Color(0xFF8E95A5) : const Color(0xFF6B7280),
        ),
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
    this.icon,
    required this.onTap,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final titleInk = isDark ? const Color(0xFFF5F6FA) : const Color(0xFF111318);
    final mutedInk = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
    final hideLeading = MediaQuery.textScalerOf(context).scale(1) > 1.5;

    Widget? resolvedLeading;
    if (!hideLeading) {
      if (leading != null) {
        resolvedLeading = leading;
      } else if (icon != null) {
        resolvedLeading = Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF222634) : const Color(0xFFF3F4F8),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 19, color: titleInk),
        );
      }
    }

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: resolvedLeading,
      title: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontSize: 15,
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
                  fontSize: 12.8,
                  color: mutedInk,
                  height: 1.35,
                ),
              ),
            ),
      trailing: Icon(AppIcons.chevronRight, size: 18, color: mutedInk),
      onTap: onTap,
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
  final _metricsAnchor = GlobalKey();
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
    final dividerCol = isDark
        ? const Color(0xFF222634)
        : const Color(0xFFF0F2F6);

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

    Widget jumpChip({
      required Key key,
      required IconData icon,
      required String label,
      required VoidCallback onTap,
    }) => ActionChip(
      key: key,
      avatar: Icon(icon, size: 16, color: titleInk),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: titleInk,
        ),
      ),
      backgroundColor: pillBg,
      side: BorderSide(color: pillBorder),
      shape: const StadiumBorder(),
      onPressed: onTap,
    );

    final page = ColoredBox(
      color: profile?.appearance.background == null
          ? canvasBg
          : Colors.transparent,
      child: FeaturePage(
        contentPadding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
        titleStyle: theme.textTheme.headlineSmall?.copyWith(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: titleInk,
          letterSpacing: -0.4,
        ),
        headerAction: IconButton(
          tooltip: 'Tài khoản và cài đặt',
          style: IconButton.styleFrom(
            backgroundColor: isDark
                ? const Color(0xFF1F222E)
                : const Color(0xFFEBEBEF),
            foregroundColor: titleInk,
            minimumSize: const Size(40, 40),
            fixedSize: const Size(40, 40),
            padding: EdgeInsets.zero,
            shape: const CircleBorder(),
          ),
          icon: const Icon(AppIcons.settings2, size: 19),
          onPressed: () => _jumpTo(_accountAnchor),
        ),
        title: 'Không gian cá nhân',
        subtitle: '',
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              jumpChip(
                key: const ValueKey('jump-profile'),
                icon: AppIcons.userRound,
                label: 'Hồ sơ',
                onTap: () => _jumpTo(_profileAnchor),
              ),
              jumpChip(
                key: const ValueKey('jump-weight'),
                icon: AppIcons.weight,
                label: 'Cân nặng',
                onTap: () => _jumpTo(_metricsAnchor),
              ),
              jumpChip(
                key: const ValueKey('jump-account'),
                icon: AppIcons.userRoundCog,
                label: 'Tài khoản',
                onTap: () => _jumpTo(_accountAnchor),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PersonalOverview(
            onEdit: !canEdit ? null : () => _editProfile(context, ref, profile),
            onCustomize: !canEdit
                ? null
                : () => _editIdentity(context, ref, profile),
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
          const SizedBox(height: 14),
          // Premium Spotlight Banner
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const [Color(0xFF231D38), Color(0xFF1A1829)]
                    : const [Color(0xFFF3EEFF), Color(0xFFFDF2F8)],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF382E5C)
                    : const Color(0xFFE5DBFF),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Material(
              type: MaterialType.transparency,
              child: _ModernMenuTile(
                key: const ValueKey('open-premium'),
                leading: const FeatureIconBadge(AppFeatureVisual.premium),
                title: 'HealthMate Premium',
                subtitle: ref.watch(premiumDemoEnabledProvider)
                    ? 'Demo không thu tiền · Trải nghiệm trọn tính năng AI'
                    : 'Gói đăng ký qua Google Play',
                onTap: () => context.push(AppRoutes.premium),
              ),
            ),
          ),

          const _SectionHeader('Thông số cơ thể & mục tiêu'),
          _ProfileCard(
            key: _profileAnchor,
            state: profileState,
            profile: profile,
            onEdit: !canEdit ? null : () => _editProfile(context, ref, profile),
            onRetry: () => _retryProfile(ref),
          ),
          if (profile != null &&
              !latest.isLoading &&
              !latest.hasError &&
              latest.value?.isNotEmpty == true) ...[
            const SizedBox(height: 12),
            _BmiCard(profile: profile, latestMetric: latest.value!.first),
          ],
          if (profile != null && latest.hasError) ...[
            const SizedBox(height: 12),
            Container(
              decoration: _modernCardDecoration(context),
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: _LoadError(
                message: 'Chưa tải được lần cân mới nhất để tính BMI.',
                onRetry: () => ref.invalidate(latestBodyMetricProvider(today)),
              ),
            ),
          ],
          const SizedBox(height: 12),
          _MetricsCard(
            key: _metricsAnchor,
            state: metricState,
            metrics: metrics,
            onAdd: !canEdit ? null : () => _editMetric(context, ref),
            busy: profileAction.isLoading,
            onEdit: (metric) => _editMetric(context, ref, metric: metric),
            onDelete: (metric) => _deleteMetric(context, ref, metric),
            onRetry: () => ref.invalidate(bodyMetricPageProvider(pageCursor)),
            pageNumber: _page + 1,
            onNewer: _page == 0 || profileAction.isLoading
                ? null
                : () => setState(() => _page--),
            onOlder:
                profileAction.isLoading ||
                    pageState.isLoading ||
                    pageState.hasError ||
                    pageState.value?.hasMore != true
                ? null
                : () {
                    final next = pageState.value!.nextCursor;
                    if (next == null) return;
                    setState(() {
                      if (_cursors.length > _page + 1) {
                        _cursors.removeRange(_page + 1, _cursors.length);
                      }
                      _cursors.add(next);
                      _page++;
                    });
                  },
          ),
          const SizedBox(height: 12),
          NutritionTargetCard(
            day: localDateOnly(ref.watch(localClockProvider)),
          ),

          const _SectionHeader('Tiện ích sức khỏe'),
          Container(
            decoration: _modernCardDecoration(context),
            clipBehavior: Clip.antiAlias,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  _ModernMenuTile(
                    key: const ValueKey('open-wellness'),
                    leading: const FeatureIconBadge(AppFeatureVisual.wellness),
                    title: 'Thói quen & kế hoạch',
                    subtitle:
                        'Nhắc bữa · Thực đơn · Bước chân · Giấc ngủ · Dưỡng chất',
                    onTap: () => context.push(AppRoutes.wellness),
                  ),
                  Divider(height: 1, indent: 68, color: dividerCol),
                  _ModernMenuTile(
                    key: const ValueKey('open-workouts'),
                    leading: const FeatureIconBadge(AppFeatureVisual.workout),
                    title: 'Tập luyện',
                    subtitle: 'Buổi tập ngắn · hướng dẫn · đồng hồ tập/nghỉ',
                    onTap: () => context.push(AppRoutes.workouts),
                  ),
                  Divider(height: 1, indent: 68, color: dividerCol),
                  _ModernMenuTile(
                    key: const ValueKey('open-goals-quests'),
                    leading: const FeatureIconBadge(AppFeatureVisual.goals),
                    title: 'Mục tiêu và nhiệm vụ hằng ngày',
                    subtitle: 'Theo dõi chuỗi ngày duy trì thói quen tốt',
                    onTap: () => context.go(AppRoutes.quest),
                  ),
                  if (ref.watch(appFeatureFlagsProvider).chatbotEnabled) ...[
                    Divider(height: 1, indent: 68, color: dividerCol),
                    _ModernMenuTile(
                      key: const ValueKey('open-chat'),
                      leading: const FeatureIconBadge(AppFeatureVisual.chatbot),
                      title: 'Trò chuyện cùng HealthMate',
                      subtitle: 'Tra cứu nhật ký và kiến thức dinh dưỡng AI',
                      onTap: () => context.go(AppRoutes.chat),
                    ),
                  ],
                  Divider(height: 1, indent: 68, color: dividerCol),
                  _ModernMenuTile(
                    key: const ValueKey('open-food-library'),
                    leading: const FeatureIconBadge(AppFeatureVisual.nutrition),
                    title: 'Thư viện món của tôi',
                    subtitle: 'Món cá nhân, công thức và khẩu phần',
                    onTap: () => context.push(AppRoutes.foodLibrary),
                  ),
                  Divider(height: 1, indent: 68, color: dividerCol),
                  _ModernMenuTile(
                    key: const ValueKey('open-personalization'),
                    icon: AppIcons.slidersHorizontal,
                    title: 'Cá nhân hóa thêm',
                    subtitle: profile?.personalization == null
                        ? 'Bổ sung mục tiêu và thói quen khi bạn sẵn sàng'
                        : profile!.personalization!.segmentLabels.join(' · '),
                    onTap: () => context.push(AppRoutes.personalization),
                  ),
                ],
              ),
            ),
          ),

          const _SectionHeader('Giao diện & dữ liệu'),
          Container(
            decoration: _modernCardDecoration(context),
            clipBehavior: Clip.antiAlias,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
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
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: titleInk,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Lựa chọn này được giữ lại trên thiết bị.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: mutedInk,
                          ),
                        ),
                        const SizedBox(height: 12),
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
                                    ? const Color(0xFF222634)
                                    : const Color(0xFFF3F4F8),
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
                                materialTapTargetSize:
                                    MaterialTapTargetSize.padded,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: dividerCol),
                  _ModernMenuTile(
                    key: const ValueKey('open-journal-export'),
                    leading: const FeatureIconBadge(AppFeatureVisual.report),
                    title: 'Xuất nhật ký CSV',
                    subtitle: 'Chọn khoảng ngày và nơi lưu tệp riêng tư',
                    onTap: () => showDialog<void>(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) => const AccountBoundDialog(
                        child: JournalExportDialog(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const _SectionHeader('Hỗ trợ & thông tin'),
          Container(
            decoration: _modernCardDecoration(context),
            clipBehavior: Clip.antiAlias,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  _ModernMenuTile(
                    key: const ValueKey('open-support'),
                    leading: const FeatureIconBadge(AppFeatureVisual.support),
                    title: 'Báo lỗi & Góp ý',
                    subtitle: 'Gửi yêu cầu và xem phản hồi từ HealthMate',
                    onTap: () => context.push(AppRoutes.support),
                  ),
                  Divider(height: 1, indent: 68, color: dividerCol),
                  _ModernMenuTile(
                    key: const ValueKey('open-about'),
                    icon: AppIcons.info,
                    title: 'Giới thiệu',
                    onTap: () => context.go(AppRoutes.about),
                  ),
                  Divider(height: 1, indent: 68, color: dividerCol),
                  _ModernMenuTile(
                    key: const ValueKey('open-privacy'),
                    icon: AppIcons.shieldCheck,
                    title: 'Quyền riêng tư',
                    onTap: () => context.go(AppRoutes.privacy),
                  ),
                  Divider(height: 1, indent: 68, color: dividerCol),
                  _ModernMenuTile(
                    key: const ValueKey('open-disclaimer'),
                    icon: AppIcons.shieldCheck,
                    title: 'Lưu ý sức khỏe',
                    onTap: () => context.go(AppRoutes.disclaimer),
                  ),
                ],
              ),
            ),
          ),

          const _SectionHeader('Tài khoản & bảo mật'),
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

  Future<void> _editMetric(
    BuildContext context,
    WidgetRef ref, {
    BodyMetric? metric,
  }) async {
    final uid = ref.read(authSessionProvider).value?.uid;
    if (uid == null) return;
    final saved = await showDialog<BodyMetricDraft>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AccountBoundDialog(
        child: BodyMetricFormDialog(
          metric: metric,
          onSave: (draft) async {
            if (ref.read(authSessionProvider).value?.uid != uid) return false;
            final controller = ref.read(profileControllerProvider.notifier);
            return metric == null
                ? controller.addBodyMetric(draft)
                : controller.updateBodyMetric(
                    metricId: metric.id,
                    draft: draft,
                  );
          },
        ),
      ),
    );
    if (saved != null &&
        context.mounted &&
        ref.read(authSessionProvider).value?.uid == uid) {
      setState(() {
        _page = 0;
        _cursors.removeRange(1, _cursors.length);
      });
      ref.invalidate(weeklyLogsProvider);
      _showSaved(
        context,
        metric == null ? 'Đã thêm lần đo.' : 'Đã cập nhật lần đo.',
      );
    }
  }

  Future<void> _deleteMetric(
    BuildContext context,
    WidgetRef ref,
    BodyMetric metric,
  ) async {
    final uid = ref.read(authSessionProvider).value?.uid;
    if (uid == null || ref.read(profileControllerProvider).isLoading) return;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AccountBoundDialog(
        child: DeleteBodyMetricDialog(
          metric: metric,
          onDelete: () async {
            if (ref.read(authSessionProvider).value?.uid != uid) return false;
            return ref
                .read(profileControllerProvider.notifier)
                .deleteBodyMetric(metric.id);
          },
        ),
      ),
    );
    if (confirmed != true ||
        !context.mounted ||
        ref.read(authSessionProvider).value?.uid != uid) {
      return;
    }
    ref.invalidate(weeklyLogsProvider);
    _showSaved(context, 'Đã xóa lần đo.');
  }

  void _retryProfile(WidgetRef ref) {
    ref.invalidate(profileBootstrapProvider);
    ref.invalidate(userProfileProvider);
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

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    super.key,
    required this.state,
    required this.profile,
    required this.onEdit,
    required this.onRetry,
  });

  final AsyncValue<UserProfile?> state;
  final UserProfile? profile;
  final VoidCallback? onEdit;
  final VoidCallback onRetry;

  Widget _statRow(
    BuildContext context, {
    required IconData icon,
    required String text,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF222634) : const Color(0xFFF3F4F8),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              icon,
              size: 16,
              color: isDark ? const Color(0xFFD1D5DB) : const Color(0xFF4B5563),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
                color: isDark
                    ? const Color(0xFFE5E7EB)
                    : const Color(0xFF1F2937),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final titleInk = isDark ? const Color(0xFFF5F6FA) : const Color(0xFF111318);
    return Container(
      decoration: _modernCardDecoration(context),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Hồ sơ',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: titleInk,
                  ),
                ),
              ),
              IconButton(
                onPressed: onEdit,
                tooltip: 'Chỉnh sửa hồ sơ',
                icon: Icon(AppIcons.squarePen, size: 19, color: titleInk),
              ),
            ],
          ),
          const SizedBox(height: 4),
          state.when(
            skipLoadingOnRefresh: false,
            loading: () => const _LoadingLine(),
            error: (error, _) =>
                _LoadError(message: _messageFor(error), onRetry: onRetry),
            data: (_) => profile == null
                ? _LoadError(
                    message: 'Chưa thể tạo hồ sơ cho tài khoản này.',
                    onRetry: onRetry,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _statRow(
                        context,
                        icon: AppIcons.userRound,
                        text: profile!.displayName.isEmpty
                            ? 'Chưa đặt tên hiển thị'
                            : profile!.displayName,
                      ),
                      _statRow(
                        context,
                        icon: AppIcons.ruler,
                        text: profile!.heightCm == null
                            ? 'Chưa nhập chiều cao'
                            : 'Chiều cao: ${profile!.heightCm} cm',
                      ),
                      _statRow(
                        context,
                        icon: AppIcons.cake,
                        text: profile!.birthDate == null
                            ? 'Chưa nhập ngày sinh'
                            : 'Ngày sinh: ${DateFormat('dd/MM/yyyy').format(profile!.birthDate!)}',
                      ),
                      _statRow(
                        context,
                        icon: AppIcons.goals,
                        text: profile!.healthGoal == null
                            ? 'Chưa chọn mục tiêu sức khỏe'
                            : 'Mục tiêu: ${profile!.healthGoal!.label}',
                      ),
                      if (profile!.targetWeightKg != null)
                        _statRow(
                          context,
                          icon: AppIcons.weight,
                          text:
                              'Cân nặng mục tiêu: ${profile!.targetWeightKg} kg',
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _BmiCard extends StatelessWidget {
  const _BmiCard({required this.profile, required this.latestMetric});

  final UserProfile profile;
  final BodyMetric latestMetric;

  @override
  Widget build(BuildContext context) {
    final locale = MaterialLocalizations.of(context);
    final measuredAt = latestMetric.measuredAt.toLocal();
    final bmi = ProfileValidation.bmi(
      heightCm: profile.heightCm,
      weightKg: latestMetric.weightKg,
    );
    if (bmi == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF132622) : const Color(0xFFECFDF5);
    final border = isDark ? const Color(0xFF1F423A) : const Color(0xFFA7F3D0);
    final fg = isDark ? const Color(0xFFD1FAE5) : const Color(0xFF065F46);

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(AppIcons.heartPulse, size: 20, color: fg),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'BMI tham khảo: ${bmi.toStringAsFixed(1)}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Lần cân mới nhất: ${latestMetric.weightKg} kg · ${DateFormat('dd/MM/yyyy').format(measuredAt)} · ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(measuredAt), alwaysUse24HourFormat: true)}',
            style: theme.textTheme.bodySmall?.copyWith(color: fg),
          ),
          const SizedBox(height: 2),
          Text(
            'Chiều cao dùng tính: ${profile.heightCm} cm',
            style: theme.textTheme.bodySmall?.copyWith(color: fg),
          ),
          const SizedBox(height: 8),
          Text(
            'Tính từ chiều cao và lần đo cân nặng mới nhất. Chỉ số này chỉ để tham khảo, không phải chẩn đoán y khoa.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: fg.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricsCard extends StatelessWidget {
  const _MetricsCard({
    super.key,
    required this.state,
    required this.metrics,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onRetry,
    required this.pageNumber,
    required this.onNewer,
    required this.onOlder,
    required this.busy,
  });

  final AsyncValue<List<BodyMetric>> state;
  final List<BodyMetric> metrics;
  final VoidCallback? onAdd;
  final ValueChanged<BodyMetric> onEdit;
  final ValueChanged<BodyMetric> onDelete;
  final VoidCallback onRetry;
  final int pageNumber;
  final VoidCallback? onNewer, onOlder;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final titleInk = isDark ? const Color(0xFFF5F6FA) : const Color(0xFF111318);
    final mutedInk = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
    final dividerCol = isDark
        ? const Color(0xFF222634)
        : const Color(0xFFF0F2F6);
    final locale = MaterialLocalizations.of(context);

    return Container(
      decoration: _modernCardDecoration(context),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final title = Text(
                'Lịch sử cân nặng',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: titleInk,
                ),
              );
              final add = FilledButton.icon(
                key: const ValueKey('add-metric'),
                onPressed: onAdd,
                style: FilledButton.styleFrom(
                  backgroundColor: titleInk,
                  foregroundColor: isDark ? Colors.black : Colors.white,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                ),
                icon: const Icon(AppIcons.plusBold, size: 16),
                label: const Text(
                  'Thêm',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              );
              if (constraints.maxWidth < 360 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.3) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    title,
                    const SizedBox(height: AppSpacing.sm),
                    Align(alignment: Alignment.centerLeft, child: add),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: title),
                  add,
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Text(
            'Trang $pageNumber · tối đa 25 lần cân. Biểu đồ: 12 lần gần nhất trên trang, đơn vị kg.',
            style: theme.textTheme.bodySmall?.copyWith(color: mutedInk),
          ),
          const SizedBox(height: 12),
          state.when(
            skipLoadingOnRefresh: false,
            loading: () => const _LoadingLine(),
            error: (error, _) =>
                _LoadError(message: _messageFor(error), onRetry: onRetry),
            data: (_) => metrics.isEmpty
                ? Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1E2230)
                          : const Color(0xFFF7F8FC),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      pageNumber == 1
                          ? 'Chưa có lần đo nào. Thêm cân nặng để bắt đầu theo dõi lịch sử.'
                          : 'Trang này không còn lần đo nào. Chọn Mới hơn để quay lại lịch sử gần đây.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: mutedInk,
                      ),
                    ),
                  )
                : Column(
                    children: [
                      WeightChart(metrics: metrics),
                      const SizedBox(height: AppSpacing.md),
                      for (final metric in metrics)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 2,
                                children: [
                                  Text(
                                    '${metric.weightKg} kg',
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: titleInk,
                                        ),
                                  ),
                                  Text(
                                    '${DateFormat('dd/MM/yyyy').format(metric.measuredAt.toLocal())} · ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(metric.measuredAt.toLocal()), alwaysUse24HourFormat: true)}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: mutedInk,
                                    ),
                                  ),
                                ],
                              ),
                              if (metric.note.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  metric.note,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: mutedInk,
                                  ),
                                ),
                              ],
                              Wrap(
                                spacing: AppSpacing.sm,
                                children: [
                                  TextButton.icon(
                                    key: ValueKey('edit-metric-${metric.id}'),
                                    onPressed: busy
                                        ? null
                                        : () => onEdit(metric),
                                    icon: const Icon(
                                      AppIcons.squarePen,
                                      size: 16,
                                    ),
                                    label: const Text('Sửa lần đo'),
                                  ),
                                  TextButton.icon(
                                    key: ValueKey('delete-metric-${metric.id}'),
                                    onPressed: busy
                                        ? null
                                        : () => onDelete(metric),
                                    style: TextButton.styleFrom(
                                      foregroundColor: theme.colorScheme.error,
                                    ),
                                    icon: const Icon(AppIcons.trash2, size: 16),
                                    label: const Text('Xóa lần đo'),
                                  ),
                                ],
                              ),
                              Divider(height: 1, color: dividerCol),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                key: const ValueKey('weight-history-newer'),
                onPressed: state.isLoading ? null : onNewer,
                icon: const Icon(AppIcons.chevronLeft, size: 16),
                label: const Text('Mới hơn'),
              ),
              TextButton.icon(
                key: const ValueKey('weight-history-older'),
                onPressed: state.isLoading ? null : onOlder,
                icon: const Icon(AppIcons.chevronRight, size: 16),
                label: const Text('Cũ hơn'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LoadingLine extends StatelessWidget {
  const _LoadingLine();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        SizedBox(width: AppSpacing.sm),
        Expanded(child: Text('Đang tải dữ liệu…')),
      ],
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          message,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(AppIcons.refreshCw, size: 16),
          label: const Text('Thử lại'),
        ),
      ],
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

String _messageFor(Object error) => switch (error) {
  ProfileFailure failure => failure.message,
  _ => 'Chưa thể tải dữ liệu. Vui lòng thử lại.',
};
