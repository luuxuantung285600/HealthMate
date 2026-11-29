import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_icons.dart';
import '../data/wellness_device.dart';
import '../providers/wellness_providers.dart';

class HealthConnectStepsCard extends ConsumerStatefulWidget {
  const HealthConnectStepsCard({super.key, this.onSynced});

  final VoidCallback? onSynced;

  @override
  ConsumerState<HealthConnectStepsCard> createState() =>
      _HealthConnectStepsCardState();
}

class _HealthConnectStepsCardState
    extends ConsumerState<HealthConnectStepsCard> {
  bool _busy = false;
  String? _statusMessage;
  bool _isError = false;

  Future<void> _connectAndSync() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      final device = ref.read(wellnessDeviceProvider);
      final perm = await device.requestHealthConnectPermissions();
      ref.invalidate(healthConnectStatusProvider);
      if (!perm.granted) {
        if (!mounted) return;
        setState(() {
          _statusMessage =
              'Chưa cấp quyền đọc bước chân trên Health Connect.';
          _isError = true;
        });
        return;
      }
      await _runSync();
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = e.message ?? 'Không thể kết nối Health Connect.';
        _isError = true;
      });
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = e.message;
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _syncNow() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      await _runSync();
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage =
            e.message ?? 'Chưa thể đồng bộ bước chân từ Health Connect.';
        _isError = true;
      });
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = e.message;
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runSync() async {
    final result = await syncHealthConnectStepsToCloud(ref);
    widget.onSynced?.call();
    if (!mounted) return;
    final numFmt = NumberFormat('#,##0', 'vi_VN');
    setState(() {
      _isError = false;
      _statusMessage = result.syncedDays > 0
          ? 'Đã đồng bộ ${result.syncedDays} ngày · hôm nay ${numFmt.format(result.todaySteps)} bước.'
          : 'Đã kết nối Health Connect · chưa có dữ liệu bước mới trong 30 ngày qua.';
    });
  }

  Future<void> _openSettings() async {
    try {
      await ref.read(wellnessDeviceProvider).openHealthConnectSettings();
      ref.invalidate(healthConnectStatusProvider);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Không thể mở cài đặt Health Connect trên thiết bị này.';
        _isError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final device = ref.watch(wellnessDeviceProvider);
    final statusAsync = ref.watch(healthConnectStatusProvider);
    final status =
        statusAsync.value ?? const HealthConnectStatus.unavailable();

    final cardBg = isDark ? const Color(0xFF171A24) : Colors.white;
    final borderColor = isDark
        ? const Color(0xFF282D3D)
        : const Color(0xFFE6E8F0);
    const accent = Color(0xFF10B981);

    final String badgeText;
    final Color badgeColor;
    if (!device.supported) {
      badgeText = 'Chỉ hỗ trợ Android';
      badgeColor = theme.colorScheme.onSurfaceVariant;
    } else if (statusAsync.isLoading) {
      badgeText = 'Đang kiểm tra…';
      badgeColor = theme.colorScheme.onSurfaceVariant;
    } else if (status.available && status.granted) {
      badgeText = 'Đã kết nối';
      badgeColor = accent;
    } else if (status.needsUpdate) {
      badgeText = 'Cần cài đặt';
      badgeColor = const Color(0xFFF59E0B);
    } else if (status.available) {
      badgeText = 'Chưa kết nối';
      badgeColor = const Color(0xFF6366F1);
    } else {
      badgeText = 'Không khả dụng';
      badgeColor = theme.colorScheme.onSurfaceVariant;
    }

    return Container(
      key: const ValueKey('health-connect-steps-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  AppIcons.activity,
                  color: accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Health Connect / Google Fit',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Đồng bộ số bước từ Google Fit & đồng hồ qua Health Connect',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeText,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: badgeColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: 10),
            Text(
              _statusMessage!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: _isError ? theme.colorScheme.error : accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (!device.supported)
            Text(
              'Mở HealthMate trên điện thoại Android để liên kết Health Connect (Google Fit tự đồng bộ bước vào Health Connect).',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else if (status.needsUpdate)
            FilledButton.icon(
              key: const ValueKey('health-connect-install'),
              onPressed: _busy ? null : _openSettings,
              icon: const Icon(AppIcons.externalLink, size: 17),
              label: const Text('Cài đặt / Cập nhật Health Connect'),
            )
          else if (!status.available)
            Text(
              'Thiết bị Android này chưa hỗ trợ Health Connect (yêu cầu Android 9+ với Health Connect). Bạn vẫn có thể dùng cảm biến đếm bước tích hợp.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else if (!status.granted)
            FilledButton.icon(
              key: const ValueKey('health-connect-connect'),
              onPressed: _busy ? null : _connectAndSync,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(AppIcons.activity, size: 17),
              label: Text(
                _busy ? 'Đang kết nối…' : 'Kết nối Health Connect / Google Fit',
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const ValueKey('health-connect-sync'),
                    onPressed: _busy ? null : _syncNow,
                    icon: _busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(AppIcons.refreshCw, size: 16),
                    label: Text(_busy ? 'Đang đồng bộ…' : 'Đồng bộ ngay'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  key: const ValueKey('health-connect-settings'),
                  onPressed: _busy ? null : _openSettings,
                  child: const Text('Cài đặt'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
