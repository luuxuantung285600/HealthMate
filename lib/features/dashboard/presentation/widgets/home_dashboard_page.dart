import 'package:flutter/material.dart';
import '../../../../core/theme/app_spacing.dart';

class HomeDashboardPage extends StatelessWidget {
  const HomeDashboardPage({
    required this.header,
    required this.hero,
    required this.children,
    super.key,
  });
  final Widget header, hero;
  final List<Widget> children;

  Widget _content(Widget child) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSpacing.contentWidth),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: child,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasColor = isDark
        ? const Color(0xFF08090D)
        : const Color(0xFFF4F6FA);
    return Material(
      color: canvasColor,
      child: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            automaticallyImplyLeading: false,
            backgroundColor: canvasColor,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            toolbarHeight: 60 * MediaQuery.textScalerOf(context).scale(1),
            titleSpacing: 0,
            title: _content(header),
          ),
          SliverToBoxAdapter(
            child: _content(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  hero,
                  const SizedBox(height: 22),
                  ...children,
                  SizedBox(height: 28 + MediaQuery.paddingOf(context).bottom),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
