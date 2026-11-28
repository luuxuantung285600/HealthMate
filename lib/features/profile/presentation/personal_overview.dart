import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/utils/local_date_key.dart';
import '../../../core/widgets/profile_avatar.dart';
import '../../../shared/providers/local_clock_provider.dart';
import '../../auth/providers/auth_providers.dart';
import '../providers/profile_providers.dart';

/// Modern Hero Identity & Goal Progress card at the top of ProfileScreen.
class PersonalOverview extends ConsumerWidget {
  const PersonalOverview({required this.onEdit, this.onCustomize, super.key});
  final VoidCallback? onEdit;
  final VoidCallback? onCustomize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(userProfileProvider);
    final session = ref.watch(authSessionProvider);
    final user =
        !state.isLoading &&
            !state.hasError &&
            !session.isLoading &&
            !session.hasError &&
            session.value?.emailVerified == true &&
            state.value?.uid == session.value?.uid
        ? state.value
        : null;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF161922) : Colors.white;
    final borderCol = isDark
        ? const Color(0xFF242836)
        : const Color(0xFFE9ECF2);
    final titleInk = isDark ? const Color(0xFFF5F6FA) : const Color(0xFF111318);
    final mutedInk = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
    final goalBg = isDark ? const Color(0xFF1E2030) : const Color(0xFFF5F3FF);
    final goalAccent = isDark
        ? const Color(0xFFA78BFA)
        : const Color(0xFF6D4AFF);

    final hasCover = user?.appearance.cover != null;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderCol),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasCover)
            SizedBox(
              height: 132,
              width: double.infinity,
              child: Image.memory(
                user!.appearance.cover!.bytes,
                key: const ValueKey('profile-cover-image'),
                width: double.infinity,
                height: 132,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox(height: 40),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const ProfileAvatar(size: 60),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.displayName.isNotEmpty == true
                                ? user!.displayName
                                : 'Hồ sơ của bạn',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: titleInk,
                              letterSpacing: -0.3,
                            ),
                          ),
                          if (user?.email.isNotEmpty == true) ...[
                            const SizedBox(height: 3),
                            Text(
                              user!.email,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontSize: 13.5,
                                color: mutedInk,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final stackButtons =
                        constraints.maxWidth < 330 ||
                        MediaQuery.textScalerOf(context).scale(1) > 1.2;
                    final identityBtn = OutlinedButton.icon(
                      key: const ValueKey('edit-profile-identity'),
                      onPressed: onCustomize,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: titleInk,
                        side: BorderSide(color: borderCol),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(AppIcons.image, size: 16),
                      label: const Text(
                        'Tên & ảnh hồ sơ',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                    final editBtn = FilledButton.tonalIcon(
                      key: const ValueKey('edit-profile'),
                      onPressed: onEdit,
                      style: FilledButton.styleFrom(
                        backgroundColor: titleInk,
                        foregroundColor: cardBg,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(AppIcons.squarePen, size: 16),
                      label: const Text(
                        'Chỉnh sửa hồ sơ',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                    if (stackButtons) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          identityBtn,
                          const SizedBox(height: 8),
                          editBtn,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: identityBtn),
                        const SizedBox(width: 10),
                        Expanded(child: editBtn),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: goalBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(AppIcons.goals, size: 18, color: goalAccent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Mục tiêu của bạn',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: goalAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        state.isLoading
                            ? 'Đang tải mục tiêu…'
                            : state.hasError
                            ? 'Chưa tải được mục tiêu. Thử lại ở phần Hồ sơ.'
                            : user?.healthGoal?.label ??
                                  'Chưa chọn mục tiêu sức khỏe',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: titleInk,
                        ),
                      ),
                      if (user?.healthGoal?.needsTargetWeight == true &&
                          user?.targetWeightKg != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Cân nặng mục tiêu: ${NumberFormat('0.###############', 'vi').format(user!.targetWeightKg)} kg',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: mutedInk,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _WeightGoalProgress(target: user.targetWeightKg!),
                      ],
                    ],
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

class _WeightGoalProgress extends ConsumerWidget {
  const _WeightGoalProgress({required this.target});
  final double target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final first = ref.watch(firstBodyMetricProvider);
    final latest = ref.watch(
      latestBodyMetricProvider(localDateOnly(ref.watch(localClockProvider))),
    );
    if (first.isLoading || latest.isLoading) {
      return const Text('Đang tải tiến độ cân nặng…');
    }
    if (first.hasError || latest.hasError) {
      return TextButton.icon(
        onPressed: () {
          ref.invalidate(firstBodyMetricProvider);
          ref.invalidate(latestBodyMetricProvider);
        },
        icon: const Icon(AppIcons.refreshCw, size: 16),
        label: const Text('Thử lại tiến độ cân nặng'),
      );
    }
    final baseline = first.value?.firstOrNull;
    final current = latest.value?.firstOrNull;
    final distance = baseline == null ? null : baseline.weightKg - target;
    final progress =
        baseline == null ||
            current == null ||
            baseline.id == current.id ||
            distance == null ||
            distance == 0
        ? null
        : ((baseline.weightKg - current.weightKg) / distance).clamp(0.0, 1.0);
    if (progress == null) {
      return Text(
        'Chưa đủ lần cân để tính tiến độ mục tiêu.',
        style: Theme.of(context).textTheme.bodySmall,
      );
    }
    final label =
        'Tiến độ so với lần cân đầu tiên đã ghi: ${(progress * 100).round()}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 7,
            semanticsLabel: label,
          ),
        ),
      ],
    );
  }
}
