import '../../../core/theme/app_icons.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import 'auth_flow_page.dart';
import '../providers/auth_providers.dart';
import '../../profile/models/profile_failure.dart';
import '../../profile/providers/profile_providers.dart';

class SessionScreen extends ConsumerWidget {
  const SessionScreen({super.key});

  static String _errorSubtitle(Object? error) {
    if (error is ProfileFailure) return error.message;
    if (error is FirebaseException) {
      return 'Lỗi kết nối (${error.code}): ${error.message ?? 'Kiểm tra kết nối rồi thử lại.'}';
    }
    if (error != null) return error.toString();
    return 'Kiểm tra kết nối rồi thử lại để tiếp tục.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    final profile = ref.watch(userProfileProvider);
    final sessionFailed = session.hasError && !session.isLoading;
    final profileFailed =
        session.value != null && profile.hasError && !profile.isLoading;
    final failed = sessionFailed || profileFailed;
    final errorDetail = sessionFailed
        ? session.error
        : profileFailed
        ? profile.error
        : null;
    return AuthFlowPage(
      title: sessionFailed
          ? 'Chưa thể mở phiên đăng nhập'
          : profileFailed
          ? 'Chưa thể mở dữ liệu tài khoản'
          : 'Đang mở HealthMate',
      subtitle: failed
          ? _errorSubtitle(errorDetail)
          : session.value == null
          ? 'Đang kiểm tra phiên đăng nhập của bạn.'
          : 'Đang tải hồ sơ của bạn.',
      children: [
        if (failed)
          FilledButton.icon(
            onPressed: () {
              // Refresh one failed dependency. Its consumers rebuild through
              // Riverpod instead of invalidating the entire startup graph.
              if (sessionFailed) {
                ref.invalidate(authSessionProvider);
                return;
              }
              final accountCheck = ref.read(accountDeletionJobProvider);
              if (accountCheck.hasError || accountCheck.isLoading) {
                ref.invalidate(accountDeletionJobProvider);
                // A pending stream keeps its future across restarts. Also
                // replace the bootstrap whose deadline has already elapsed.
                if (accountCheck.isLoading) {
                  ref.invalidate(profileBootstrapProvider);
                }
              } else {
                ref.invalidate(profileBootstrapProvider);
              }
            },
            icon: const Icon(AppIcons.refreshCw),
            label: const Text('Thử lại'),
          )
        else
          const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Đang kiểm tra phiên đăng nhập',
              ),
            ),
          ),
      ],
    );
  }
}
