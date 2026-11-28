import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'profile_avatar.dart';

class FeaturePage extends StatelessWidget {
  const FeaturePage({
    required this.title,
    required this.subtitle,
    required this.children,
    this.compactHeader = false,
    this.showProfileAvatar = false,
    this.headerAction,
    this.contentPadding,
    this.titleStyle,
    this.headerGap,
    super.key,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final bool compactHeader;
  final bool showProfileAvatar;
  final Widget? headerAction;
  final EdgeInsetsGeometry? contentPadding;
  final TextStyle? titleStyle;
  final double? headerGap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.contentWidth,
              ),
              child: Padding(
                padding:
                    contentPadding ??
                    EdgeInsets.all(
                      compactHeader ? AppSpacing.md : AppSpacing.lg,
                    ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (showProfileAvatar) ...[
                          const ProfileAvatar(size: 40),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              title,
                              style:
                                  titleStyle ??
                                  theme.textTheme.headlineSmall?.copyWith(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.4,
                                  ),
                            ),
                          ),
                        ),
                        ?headerAction,
                      ],
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    SizedBox(
                      height:
                          headerGap ??
                          (compactHeader ? AppSpacing.md : AppSpacing.lg),
                    ),
                    ...children,
                    const SizedBox(height: AppSpacing.xl),
                    const HealthDisclaimer(),
                    if (bottomInset > 0) SizedBox(height: bottomInset),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class HealthDisclaimer extends StatelessWidget {
  const HealthDisclaimer({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      'HealthMate hỗ trợ theo dõi thói quen, không thay thế tư vấn y tế.',
      textAlign: TextAlign.center,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
