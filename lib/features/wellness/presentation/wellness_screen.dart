import '../../../core/theme/app_icons.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/utils/local_date_key.dart';
import '../../../shared/providers/local_clock_provider.dart';
import '../../../core/widgets/confirmed_save.dart';
import '../../auth/providers/auth_providers.dart';
import '../../food_library/presentation/food_nutrition_text.dart';
import '../../food_library/presentation/food_portion_dialog.dart';
import '../../nutrition/models/extra_nutrients.dart';
import '../../nutrition/models/food_catalog_search.dart';
import '../../nutrition/models/food_diet.dart';
import '../../nutrition/models/food_avoidance.dart';
import '../../nutrition_targets/providers/nutrition_target_providers.dart';
import '../../nutrition/presentation/food_diet_filter.dart';
import '../../nutrition/presentation/food_photo_thumbnail.dart';
import '../../journal/presentation/journal_nutrition_overview.dart';
import '../../nutrition_targets/models/nutrition_target.dart';
import '../../profile/providers/profile_providers.dart';
import '../../nutrition/models/nutrition_models.dart';
import '../../nutrition/presentation/meal_form_dialog.dart';
import '../../nutrition/providers/nutrition_providers.dart';
import '../models/wellness_models.dart';
import '../models/meal_plan_suggestion.dart';
import '../providers/wellness_providers.dart';
import '../providers/sleep_insight_providers.dart';
import 'analog_clock_dial.dart';
import 'energy_panel.dart';
import 'delete_meal_plan_dialog.dart';
import 'health_connect_steps_card.dart';
import 'meal_plan_ai_wizard.dart';
import 'meal_plan_suggestion_dialog.dart';
import 'sleep_insights.dart';
import 'wao_steps_view.dart';
import 'weight_progress_panel.dart';
import 'wellness_hub.dart';
import '../../../core/theme/reference_palette.dart';

class WellnessScreen extends StatefulWidget {
  const WellnessScreen({super.key, this.initialTab = -1});
  final int initialTab;
  @override
  State<WellnessScreen> createState() => _WellnessScreenState();
}

class _WellnessScreenState extends State<WellnessScreen> {
  late int _tab = widget.initialTab.clamp(-1, 5);
  final _tabScroll = ScrollController();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _tab >= 3 && _tabScroll.hasClients) {
        _tabScroll.jumpTo(_tabScroll.position.maxScrollExtent);
      }
    });
  }

  @override
  void dispose() {
    _tabScroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant WellnessScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _tab = widget.initialTab.clamp(-1, 5);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _tab == -1,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _tab >= 0) setState(() => _tab = -1);
    },
    child: Scaffold(
      body: _tab == -1
          ? WellnessHub(onOpen: (tab) => setState(() => _tab = tab))
          : AppCanvas(
              child: Column(
                children: [
                  AppBar(
                    title: Text(
                      const [
                        'Nhắc bữa',
                        'Thực đơn',
                        'Bước chân',
                        'Giấc ngủ',
                        'Dưỡng chất',
                        'Chỉ số sức khỏe',
                      ][_tab],
                    ),
                    leading: BackButton(
                      onPressed: () => setState(() => _tab = -1),
                    ),
                    actions: [
                      IconButton(
                        tooltip: 'Tất cả thói quen',
                        onPressed: () => setState(() => _tab = -1),
                        icon: const Icon(AppIcons.layoutGrid),
                      ),
                    ],
                  ),
                  SingleChildScrollView(
                    controller: _tabScroll,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        for (final e in [
                          'Nhắc bữa',
                          'Thực đơn',
                          'Bước chân',
                          'Giấc ngủ',
                          'Dưỡng chất',
                          'Chỉ số sức khỏe',
                        ].indexed)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              key: ValueKey('wellness-tab-${e.$1}'),
                              label: Text(e.$2),
                              selected: _tab == e.$1,
                              onSelected: (_) => setState(() => _tab = e.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: KeyedSubtree(
                      key: ValueKey(_tab),
                      child: switch (_tab) {
                        0 => const ReminderPanel(),
                        1 => const MealPlannerPanel(),
                        2 => const StepPanel(),
                        3 => const SleepPanel(),
                        4 => const NutrientPanel(),
                        _ => const WeightProgressPanel(),
                      },
                    ),
                  ),
                ],
              ),
            ),
    ),
  );
}

Widget _problem(VoidCallback retry) => Column(
  children: [
    const Text(
      'Chưa tải/lưu được dữ liệu. Kiểm tra mạng và quyền truy cập, rồi thử lại.',
    ),
    TextButton(onPressed: retry, child: const Text('Thử lại')),
  ],
);

String _failure(Object error) => error is FormatException
    ? error.message
    : error is PlatformException
    ? (error.message ?? 'Chưa thể thực hiện trên thiết bị.')
    : 'Chưa xác nhận được thao tác. Kiểm tra mạng/quyền truy cập và thử lại.';

abstract class WellnessPanelState<T extends ConsumerStatefulWidget>
    extends ConsumerState<T> {
  bool busy = false;
  String? message;
  Future<bool> act(Future<void> Function(String uid) operation) async {
    if (busy) return false;
    final uid = ref.read(authSessionProvider).value?.uid;
    if (uid == null) return false;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await operation(uid);
      if (!mounted || ref.read(authSessionProvider).value?.uid != uid) {
        return false;
      }
      setState(() => message = 'Đã hoàn tất.');
      return true;
    } catch (e) {
      if (mounted && ref.read(authSessionProvider).value?.uid == uid) {
        setState(() => message = _failure(e));
      }
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget feedback() => Column(
    children: [
      if (busy) const LinearProgressIndicator(),
      if (message != null)
        Padding(padding: const EdgeInsets.all(8), child: Text(message!)),
    ],
  );
}

class ReminderPanel extends ConsumerStatefulWidget {
  const ReminderPanel({super.key});
  @override
  ConsumerState<ReminderPanel> createState() => _ReminderPanelState();
}

class _ReminderPanelState extends WellnessPanelState<ReminderPanel> {
  MealType _selectedMeal = MealType.breakfast;
  int _hour = 7;
  int _minute = 0;
  bool _syncedInitial = false;
  late final TextEditingController _hourController;
  late final TextEditingController _minuteController;

  @override
  void initState() {
    super.initState();
    _hourController = TextEditingController(text: '07');
    _minuteController = TextEditingController(text: '00');
  }

  @override
  void dispose() {
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  void _setClockTime(int h, int m, {bool updateFields = true}) {
    final clampedH = h.clamp(0, 23);
    final clampedM = m.clamp(0, 59);
    setState(() {
      _hour = clampedH;
      _minute = clampedM;
    });
    if (updateFields) {
      _hourController.text = clampedH.toString().padLeft(2, '0');
      _minuteController.text = clampedM.toString().padLeft(2, '0');
    }
  }

  void _selectMeal(MealType meal, List<MealReminder> reminders) {
    final existing = reminders.where((r) => r.meal == meal).firstOrNull;
    setState(() => _selectedMeal = meal);
    if (existing != null) {
      _setClockTime(existing.minute ~/ 60, existing.minute % 60);
    }
  }

  Future<void> _saveCurrentReminder(List<MealReminder> reminders) async {
    final parsedH = int.tryParse(_hourController.text.trim()) ?? _hour;
    final parsedM = int.tryParse(_minuteController.text.trim()) ?? _minute;
    final h = parsedH.clamp(0, 23);
    final m = parsedM.clamp(0, 59);
    _setClockTime(h, m);
    final totalMinutes = h * 60 + m;
    final updated = [
      for (final value in reminders)
        value.meal == _selectedMeal
            ? MealReminder(_selectedMeal, totalMinutes, enabled: true)
            : value,
    ];
    await act(
      (_) => ref.read(localWellnessProvider.notifier).saveReminders(updated),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final state = ref.watch(localWellnessProvider);
    final cardBg = isDark ? const Color(0xFF171822) : Colors.white;
    final borderCol = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        feedback(),
        state.when(
          skipLoadingOnReload: false,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) =>
              _problem(() => ref.invalidate(localWellnessProvider)),
          data: (local) {
            if (!local.available) {
              return const Text(
                'Nhắc bữa cục bộ hiện hỗ trợ ứng dụng Android.',
              );
            }
            if (!_syncedInitial && local.reminders.isNotEmpty) {
              _syncedInitial = true;
              final first =
                  local.reminders
                      .where((r) => r.meal == _selectedMeal)
                      .firstOrNull ??
                  local.reminders.first;
              _selectedMeal = first.meal;
              _hour = first.minute ~/ 60;
              _minute = first.minute % 60;
              _hourController.text = _hour.toString().padLeft(2, '0');
              _minuteController.text = _minute.toString().padLeft(2, '0');
            }

            final activeReminders =
                local.reminders.where((r) => r.enabled).toList();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Meal selector chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final r in local.reminders) ...[
                        ChoiceChip(
                          label: Text(r.meal.label),
                          selected: _selectedMeal == r.meal,
                          onSelected: (_) =>
                              _selectMeal(r.meal, local.reminders),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Large interactive analog clock dial (Image 2)
                Center(
                  child: InteractiveAnalogClockDial(
                    hour: _hour,
                    minute: _minute,
                    size: 248,
                    onChanged: (h, m) => _setClockTime(h, m),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Kéo vòng ngoài để chỉnh phút · vòng trong để chỉnh giờ',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),

                // Digital time display + manual HH:mm input
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 74,
                      child: TextField(
                        key: const ValueKey('reminder-hour-input'),
                        controller: _hourController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        maxLength: 2,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                        decoration: InputDecoration(
                          counterText: '',
                          filled: true,
                          fillColor: cardBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                        ),
                        onChanged: (v) {
                          final val = int.tryParse(v);
                          if (val != null && val >= 0 && val <= 23) {
                            _setClockTime(val, _minute, updateFields: false);
                          }
                        },
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        ':',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 74,
                      child: TextField(
                        key: const ValueKey('reminder-minute-input'),
                        controller: _minuteController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        maxLength: 2,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                        decoration: InputDecoration(
                          counterText: '',
                          filled: true,
                          fillColor: cardBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                        ),
                        onChanged: (v) {
                          final val = int.tryParse(v);
                          if (val != null && val >= 0 && val <= 59) {
                            _setClockTime(_hour, val, updateFields: false);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Save button
                FilledButton.icon(
                  key: const ValueKey('reminder-save-time'),
                  onPressed: busy
                      ? null
                      : () => _saveCurrentReminder(local.reminders),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(AppIcons.check),
                  label: Text(
                    'Lưu giờ nhắc ${_selectedMeal.label}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Saved schedule summary box ("khung số giờ vừa set")
                Container(
                  key: const ValueKey('reminder-saved-summary'),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(AppIcons.clock3, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              activeReminders.isEmpty
                                  ? 'Chưa bật khung giờ nhắc nào'
                                  : 'Khung giờ nhắc đã đặt (${activeReminders.length})',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      for (final r in local.reminders)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () =>
                                _selectMeal(r.meal, local.reminders),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: r.enabled
                                    ? theme.colorScheme.primary.withValues(
                                        alpha: 0.12,
                                      )
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: r.enabled
                                      ? theme.colorScheme.primary.withValues(
                                          alpha: 0.35,
                                        )
                                      : borderCol,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    '${(r.minute ~/ 60).toString().padLeft(2, '0')}:${(r.minute % 60).toString().padLeft(2, '0')}',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: r.enabled
                                          ? theme.colorScheme.primary
                                          : theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      r.meal.label,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                  Switch.adaptive(
                                    key: ValueKey('reminder-${r.meal.name}'),
                                    value: r.enabled,
                                    onChanged: busy
                                        ? null
                                        : (enabled) => act(
                                            (_) => ref
                                                .read(
                                                  localWellnessProvider
                                                      .notifier,
                                                )
                                                .saveReminders([
                                                  for (final value
                                                      in local.reminders)
                                                    value.meal == r.meal
                                                        ? MealReminder(
                                                            r.meal,
                                                            r.minute,
                                                            enabled: enabled,
                                                          )
                                                        : value,
                                                ]),
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  key: const ValueKey('test-meal-reminder'),
                  onPressed: busy
                      ? null
                      : () => act((uid) async {
                          final device = ref.read(wellnessDeviceProvider);
                          if (!await device.requestNotifications()) {
                            throw const FormatException(
                              'Chưa được cấp quyền thông báo.',
                            );
                          }
                          if (ref.read(authSessionProvider).value?.uid != uid) {
                            return;
                          }
                          await device.testReminder(uid);
                        }),
                  child: const Text('Thử thông báo'),
                ),
                const SizedBox(height: 8),
                Text(
                  'Nếu bữa đã được ghi nhận trong ngày, lời nhắc hôm đó sẽ tự bỏ qua.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class SleepPanel extends ConsumerStatefulWidget {
  const SleepPanel({super.key});
  @override
  ConsumerState<SleepPanel> createState() => _SleepPanelState();
}

class _SleepPanelState extends WellnessPanelState<SleepPanel> {
  Timer? _tick;
  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String duration(Duration d) => d.isNegative
      ? 'Đồng hồ thiết bị đã thay đổi'
      : '${d.inHours} giờ ${d.inMinutes % 60} phút';
  Future<void> edit({SleepLog? log, DateTime? timerStart}) async {
    final now = DateTime.now();
    final uid = ref.read(authSessionProvider).value?.uid;
    if (uid == null) return;
    final result = await showDialog<(DateTime, DateTime)>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AccountBoundDialog(
        child: SleepTimeDialog(
          start:
              log?.start ??
              timerStart ??
              now.subtract(const Duration(hours: 8)),
          end: log?.end ?? now,
          onSave: (times) async {
            if (ref.read(authSessionProvider).value?.uid != uid) return false;
            await ref
                .read(wellnessRepositoryProvider)
                .saveSleep(
                  uid,
                  times.$1,
                  times.$2,
                  id: log?.id,
                  finishTimer: timerStart != null,
                  expectedTimerStart: timerStart,
                );
            if (ref.read(authSessionProvider).value?.uid == uid) {
              ref.invalidate(sleepRangeProvider);
            }
            return ref.read(authSessionProvider).value?.uid == uid;
          },
        ),
      ),
    );
    if (result == null ||
        !mounted ||
        ref.read(authSessionProvider).value?.uid != uid) {
      return;
    }
    setState(() => message = 'Đã lưu giờ ngủ.');
  }

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(sleepStartProvider),
        history = ref.watch(sleepHistoryProvider);
    final format = DateFormat('dd/MM HH:mm');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Giờ ngủ do bạn tự ghi nhận'),
        const Text(
          'Bấm khi đi ngủ và khi thức dậy. Đây là khoảng thời gian tự ghi, không đo giai đoạn hay chất lượng giấc ngủ.',
        ),
        feedback(),
        active.when(
          skipLoadingOnReload: false,
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => _problem(() => ref.invalidate(sleepStartProvider)),
          data: (start) => start == null
              ? FilledButton(
                  key: const ValueKey('start-sleep'),
                  onPressed: busy
                      ? null
                      : () => act(
                          (uid) => ref
                              .read(wellnessRepositoryProvider)
                              .startSleep(uid),
                        ),
                  child: const Text('Bắt đầu ngủ'),
                )
              : Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Text('Bắt đầu: ${format.format(start.toLocal())}'),
                        Text(duration(DateTime.now().difference(start))),
                        FilledButton(
                          key: const ValueKey('finish-sleep'),
                          onPressed: busy
                              ? null
                              : () => edit(timerStart: start),
                          child: const Text('Đã thức dậy · kiểm tra giờ'),
                        ),
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => act(
                                  (uid) => ref
                                      .read(wellnessRepositoryProvider)
                                      .cancelSleep(uid),
                                ),
                          child: const Text('Hủy lần đếm'),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
        OutlinedButton(
          key: const ValueKey('manual-sleep'),
          onPressed: busy ? null : () => edit(),
          child: const Text('Thêm giờ ngủ thủ công'),
        ),
        const SizedBox(height: 12),
        const SleepInsights(),
        const BedtimeReminderPanel(),
        const Text('Lịch sử · 60 lần gần nhất'),
        history.when(
          skipLoadingOnReload: false,
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => _problem(() => ref.invalidate(sleepHistoryProvider)),
          data: (logs) => logs.isEmpty
              ? const Text('Chưa ghi giờ ngủ.')
              : Column(
                  children: [
                    for (final log in logs)
                      Card(
                        child: ListTile(
                          title: Text(duration(log.duration)),
                          subtitle: Text(
                            '${format.format(log.start.toLocal())} → ${format.format(log.end.toLocal())}',
                          ),
                          onTap: busy ? null : () => edit(log: log),
                          trailing: IconButton(
                            tooltip: 'Xóa lần ngủ',
                            icon: const Icon(AppIcons.trash2),
                            onPressed: busy
                                ? null
                                : () async {
                                    if (await _confirm(
                                          context,
                                          'Xóa lần ghi giờ ngủ này?',
                                          ref,
                                        ) &&
                                        mounted) {
                                      await act((uid) async {
                                        await ref
                                            .read(wellnessRepositoryProvider)
                                            .deleteSleep(uid, log.id);
                                        if (ref
                                                .read(authSessionProvider)
                                                .value
                                                ?.uid ==
                                            uid) {
                                          ref.invalidate(sleepRangeProvider);
                                        }
                                      });
                                    }
                                  },
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

Future<bool> _confirm(BuildContext context, String text, WidgetRef ref) async {
  final uid = ref.read(authSessionProvider).value?.uid;
  final accepted =
      await showDialog<bool>(
        context: context,
        builder: (c) => AccountBoundDialog(
          child: AlertDialog(
            title: Text(text),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Hủy'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Xác nhận'),
              ),
            ],
          ),
        ),
      ) ??
      false;
  return context.mounted &&
      ref.read(authSessionProvider).value?.uid == uid &&
      accepted;
}

class SleepTimeDialog extends StatefulWidget {
  const SleepTimeDialog({
    required this.start,
    required this.end,
    this.onSave,
    super.key,
  });
  final DateTime start, end;
  final Future<bool> Function((DateTime, DateTime))? onSave;
  @override
  State<SleepTimeDialog> createState() => _SleepTimeDialogState();
}

class _SleepTimeDialogState extends State<SleepTimeDialog>
    with ConfirmedSave<(DateTime, DateTime), SleepTimeDialog> {
  late DateTime start = widget.start.toLocal(), end = widget.end.toLocal();
  String? error;
  Future<void> pick(bool first) async {
    final current = first ? start : end, now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      builder: (_, child) => AccountBoundDialog(child: child!),
      initialDate: current.isAfter(now) ? now : current,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      builder: (_, child) => AccountBoundDialog(child: child!),
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) return;
    final value = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (first) {
        start = value;
      } else {
        end = value;
      }
      error = null;
    });
  }

  @override
  Widget build(BuildContext context) => guardSave(
    AlertDialog(
      title: const Text('Kiểm tra giờ ngủ'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: const Text('Đi ngủ'),
            subtitle: Text(DateFormat('dd/MM/yyyy HH:mm').format(start)),
            onTap: () => pick(true),
          ),
          ListTile(
            title: const Text('Thức dậy'),
            subtitle: Text(DateFormat('dd/MM/yyyy HH:mm').format(end)),
            onTap: () => pick(false),
          ),
          if (error != null) Text(error!),
          saveFeedback(),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          key: const ValueKey('save-sleep'),
          onPressed: () {
            final validation = SleepLog.validate(start, end, DateTime.now());
            if (validation != null) {
              setState(() => error = validation);
              return;
            }
            saveDraft((start, end), widget.onSave);
          },
          child: const Text('Lưu'),
        ),
      ],
    ),
  );
}

class StepPanel extends ConsumerStatefulWidget {
  const StepPanel({super.key});
  @override
  ConsumerState<StepPanel> createState() => _StepPanelState();
}

class _StepPanelState extends WellnessPanelState<StepPanel>
    with WidgetsBindingObserver {
  Timer? tick;
  Map<String, dynamic>? snapshot;
  bool reading = false;
  String? owner;
  DateTime? lastSync;
  int? lastSyncedCount;
  String? lastSyncedDay;
  String? lastAttemptDay;
  String? syncError;
  bool _visible = true;
  bool _resumed = true;
  int _generation = 0;
  @override
  void initState() {
    super.initState();
    _resumed =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _updatePolling();
  }

  void _updatePolling() {
    tick?.cancel();
    tick = null;
    if (!mounted || !_visible || !_resumed) return;
    tick = Timer.periodic(const Duration(seconds: 3), (_) => refresh());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) refresh(retrySync: true);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void dispose() {
    _generation++;
    tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    _updatePolling();
  }

  Future<void> refresh({bool retrySync = false}) async {
    if (reading || !mounted || !_visible || !_resumed) return;
    final uid = ref.read(authSessionProvider).value?.uid;
    if (uid == null) return;
    final generation = _generation;
    bool current() =>
        mounted &&
        generation == _generation &&
        ref.read(authSessionProvider).value?.uid == uid;
    reading = true;
    try {
      final local = await ref.read(localWellnessProvider.future);
      if (!local.available || local.uid != uid) {
        if (current()) {
          setState(() {
            owner = uid;
            snapshot = {'supported': false};
          });
        }
        return;
      }
      if (!current() || !_visible || !_resumed) return;
      final data = await ref.read(wellnessDeviceProvider).steps(uid);
      if (!current() || !_visible || !_resumed) return;
      if (owner != uid) {
        lastSync = null;
        lastSyncedCount = null;
        lastSyncedDay = null;
        lastAttemptDay = null;
        syncError = null;
      }
      setState(() {
        owner = uid;
        snapshot = data;
      });
      final now = ref.read(currentLocalTimeProvider)();
      final day = localDateKey(now);
      final row = (data['days'] as Map?)?[day] as Map?;
      if (row != null &&
          (lastSyncedDay != day || row['steps'] != lastSyncedCount) &&
          (retrySync ||
              lastAttemptDay != day ||
              lastSync == null ||
              now.isBefore(lastSync!) ||
              now.difference(lastSync!) > const Duration(minutes: 1))) {
        lastSync = now;
        lastAttemptDay = day;
        try {
          await ref.read(wellnessRepositoryProvider).syncSteps(uid, {
            'day': day,
            ...Map<String, dynamic>.from(row),
          });
          if (current()) {
            setState(() {
              lastSyncedCount = row['steps'] as int;
              lastSyncedDay = day;
              syncError = null;
            });
          }
        } catch (_) {
          if (current()) {
            setState(
              () => syncError =
                  'Bước chân đang giữ trên máy; chưa đồng bộ máy chủ. Có thể thử lại.',
            );
          }
        }
      }
    } catch (e) {
      if (current()) {
        setState(() => message = _failure(e));
      }
    } finally {
      if (generation == _generation) reading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(stepHistoryProvider);
    final currentUid = ref.watch(authSessionProvider).value?.uid;
    ref.listen(authSessionProvider.select((value) => value.value?.uid), (
      before,
      after,
    ) {
      if (before == after) return;
      _generation++;
      reading = false;
      owner = null;
      snapshot = null;
      message = null;
      syncError = null;
      _updatePolling();
    });
    final currentSnapshot = owner == currentUid ? snapshot : null;
    final today = localDateOnly(ref.watch(localClockProvider));
    final day = localDateKey(today);
    final row = (currentSnapshot?['days'] as Map?)?[day] as Map?;
    final supported = currentSnapshot?['supported'] == true;
    final running = currentSnapshot?['running'] == true;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF151822) : Colors.white;
    final borderCol = isDark
        ? const Color(0xFF262B3A)
        : const Color(0xFFE4E7F0);

    final syncSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        feedback(),
        if (syncError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              syncError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        HealthConnectStepsCard(onSynced: refresh),
        if (supported) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cảm biến bước chân trên máy',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            row == null
                                ? (running
                                      ? 'Đang theo dõi · chưa ghi bước hôm nay'
                                      : 'Đang tắt')
                                : '${row['steps']} bước hôm nay · ${running ? 'đang theo dõi' : 'đang tắt'}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        key: const ValueKey('toggle-steps'),
                        onPressed: busy
                            ? null
                            : () async {
                                await act((uid) async {
                                  final device = ref.read(
                                    wellnessDeviceProvider,
                                  );
                                  if (running) {
                                    await device.stopSteps(uid);
                                  } else {
                                    if (!await device.requestMotion() ||
                                        !await device.requestNotifications()) {
                                      throw const FormatException(
                                        'Cần quyền Hoạt động thể chất và thông báo để bật theo dõi.',
                                      );
                                    }
                                    if (ref
                                            .read(authSessionProvider)
                                            .value
                                            ?.uid !=
                                        uid) {
                                      return;
                                    }
                                    await device.startSteps(uid);
                                  }
                                });
                                await Future<void>.delayed(
                                  const Duration(milliseconds: 500),
                                );
                                await refresh();
                              },
                        child: Text(running ? 'Dừng đếm bước' : 'Bật đếm bước'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: busy
                            ? null
                            : () => act((uid) async {
                                final data = await ref
                                    .read(wellnessDeviceProvider)
                                    .steps(uid);
                                for (final entry
                                    in ((data['days'] as Map?) ?? {}).entries) {
                                  if (ref
                                          .read(authSessionProvider)
                                          .value
                                          ?.uid !=
                                      uid) {
                                    return;
                                  }
                                  await ref
                                      .read(wellnessRepositoryProvider)
                                      .syncSteps(uid, {
                                        'day': entry.key,
                                        ...Map<String, dynamic>.from(
                                          entry.value as Map,
                                        ),
                                      });
                                }
                              }),
                        child: const Text('Đồng bộ máy'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );

    return WaoStepsView(
      today: today,
      history: history.value ?? const <StepDay>[],
      todayDeviceSteps: row?['steps'] as int?,
      syncSection: syncSection,
      energyCard: StepEnergyCard(steps: row?['steps'] as int?),
    );
  }
}

class NutrientPanel extends ConsumerStatefulWidget {
  const NutrientPanel({super.key});
  @override
  ConsumerState<NutrientPanel> createState() => _NutrientPanelState();
}

class _NutrientPanelState extends ConsumerState<NutrientPanel> {
  DateTime day = localDateOnly(DateTime.now());
  @override
  Widget build(BuildContext context) {
    final meals = ref.watch(mealLogsProvider(day));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        OutlinedButton.icon(
          icon: const Icon(AppIcons.calendar),
          label: Text(DateFormat('dd/MM/yyyy').format(day)),
          onPressed: () async {
            final date = await showDatePicker(
              context: context,
              initialDate: day,
              firstDate: DateTime(2020),
              lastDate: DateTime.now(),
            );
            if (date != null && mounted) {
              setState(() => day = localDateOnly(date));
            }
          },
        ),
        const Text(
          'Dưỡng chất mở rộng chỉ dùng số liệu có nguồn hoặc bạn nhập từ nhãn. Quét ảnh không xác minh được các giá trị này.',
        ),
        meals.when(
          skipLoadingOnReload: false,
          loading: () => const LinearProgressIndicator(),
          error: (_, _) =>
              _problem(() => ref.invalidate(mealLogsProvider(day))),
          data: (logs) {
            final items = logs.expand((m) => m.items).toList();
            if (items.isEmpty) {
              return const Text('Chưa ghi bữa ăn trong ngày này.');
            }
            return Column(
              children: [
                for (final n in ExtraNutrient.values)
                  Builder(
                    builder: (_) {
                      final known = items
                          .where(
                            (i) =>
                                i.nutrition.extraNutrients.containsKey(n.name),
                          )
                          .toList();
                      final value = known.fold<double>(
                        0,
                        (sum, i) => sum + i.nutrition.extraNutrients[n.name]!,
                      );
                      return Card(
                        child: ListTile(
                          title: Text(n.label),
                          trailing: Text(
                            known.isEmpty
                                ? 'Chưa có dữ liệu'
                                : '${foodNumber(value)} ${n.unit}',
                          ),
                          subtitle: Text(
                            known.length == items.length
                                ? 'Đủ dữ liệu trong các món đã ghi'
                                : 'Mới biết ${known.length}/${items.length} món · chưa phải tổng đầy đủ',
                          ),
                        ),
                      );
                    },
                  ),
                const Text(
                  'Sửa/nhập các giá trị còn thiếu tại Thư viện món → Món của tôi → Dưỡng chất mở rộng, rồi chọn đúng món cho lần ghi mới. Không tự sửa lịch sử cũ.',
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class MealPlannerPanel extends ConsumerStatefulWidget {
  const MealPlannerPanel({super.key});
  @override
  ConsumerState<MealPlannerPanel> createState() => _MealPlannerPanelState();
}

class _MealPlannerPanelState extends WellnessPanelState<MealPlannerPanel> {
  bool suggesting = false;
  late DateTime week;
  int _selectedDayIndex = 0;
  FoodDietPreference? _dietOverride;

  FoodDietPreference _effectiveDiet(Object? dietAnswer) =>
      _dietOverride ?? FoodDietPreference.fromAnswer(dietAnswer);

  @override
  void initState() {
    super.initState();
    week = localDateOnly(ref.read(currentLocalTimeProvider)());
    ref.listenManual(authSessionProvider.select((s) => s.value?.uid), (
      before,
      after,
    ) {
      if (before != after) _planSessionGeneration++;
    });
  }

  int _planSessionGeneration = 0;
  bool _currentPlanSession(String uid, int generation) =>
      mounted &&
      generation == _planSessionGeneration &&
      ref.read(authSessionProvider).value?.uid == uid &&
      ref.read(authRepositoryProvider).currentUid == uid;

  Future<void> remove(PlannedMeal plan) async {
    if (busy || suggesting) return;
    final uid = ref.read(authSessionProvider).value?.uid;
    final generation = _planSessionGeneration;
    if (uid == null || !_currentPlanSession(uid, generation)) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final deleted = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AccountBoundDialog(
          child: DeleteMealPlanDialog(
            plan: plan,
            onDelete: () async {
              if (!_currentPlanSession(uid, generation)) return false;
              await ref
                  .read(wellnessRepositoryProvider)
                  .deletePlan(uid, plan.id, expected: plan);
              return _currentPlanSession(uid, generation);
            },
          ),
        ),
      );
      if (deleted == true && _currentPlanSession(uid, generation)) {
        setState(() => message = 'Đã xóa kế hoạch. Nhật ký được giữ nguyên.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit(
    DateTime date,
    MealType type, {
    PlannedMeal? existing,
  }) async {
    final uid = ref.read(authSessionProvider).value?.uid;
    if (uid == null) return;
    await act((_) async {
      final catalog = await ref.read(foodCatalogProvider.future);
      final profile = await ref
          .read(userProfileProvider.future)
          .timeout(const Duration(seconds: 15));
      if (profile == null) {
        throw const FormatException(
          'Chưa tải được hồ sơ và thực phẩm cần tránh. Hãy thử lại.',
        );
      }
      if (!mounted || ref.read(authSessionProvider).value?.uid != uid) return;
      final draft = await showDialog<MealDraft>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AccountBoundDialog(
          child: PlanMealDialog(
            date: date,
            type: type,
            catalog: catalog,
            initialDiet: _effectiveDiet(profile.personalization?['diet']),
            avoidance: FoodAvoidance.fromText(
              profile.personalization?['avoidFoods'],
            ),
            items: existing?.items ?? [],
            onSave: (draft) async {
              if (!mounted ||
                  ref.read(authSessionProvider).value?.uid != uid ||
                  ref.read(authRepositoryProvider).currentUid != uid) {
                return false;
              }
              await ref.read(wellnessRepositoryProvider).savePlan(uid, draft);
              return mounted &&
                  ref.read(authSessionProvider).value?.uid == uid &&
                  ref.read(authRepositoryProvider).currentUid == uid;
            },
          ),
        ),
      );
      if (draft == null) return;
    });
  }

  Future<void> log(PlannedMeal plan) async {
    final now = ref.read(currentLocalTimeProvider)();
    if (localDateOnly(plan.date).isAfter(localDateOnly(now))) return;
    final uid = ref.read(authSessionProvider).value?.uid;
    if (uid == null) return;
    await act((_) async {
      final repo = ref.read(wellnessRepositoryProvider);
      if (await repo.existingPlanMeal(uid, plan.id)) {
        if (mounted && ref.read(authSessionProvider).value?.uid == uid) {
          setState(() => message = 'Bữa đã có trong Nhật ký.');
        }
        return;
      }
      // Reconciliation may have cleared a legacy marker and changed its version.
      final refreshed = await repo.loadPlan(uid, plan.id);
      if (refreshed == null) {
        throw const FormatException('Kế hoạch đã bị xóa. Hãy tải lại.');
      }
      final catalog = await ref.read(foodCatalogProvider.future);
      final profile = await ref
          .read(userProfileProvider.future)
          .timeout(const Duration(seconds: 15));
      if (profile == null) {
        throw const FormatException(
          'Chưa tải được hồ sơ và thực phẩm cần tránh. Hãy thử lại.',
        );
      }
      if (!mounted || ref.read(authSessionProvider).value?.uid != uid) return;
      String? saveError;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AccountBoundDialog(
          child: MealFormDialog(
            catalog: catalog,
            initialDiet: _effectiveDiet(profile.personalization?['diet']),
            avoidance: FoodAvoidance.fromText(
              profile.personalization?['avoidFoods'],
            ),
            initialItems: refreshed.items,
            initialType: plan.type,
            initialConsumedAt: plan.date == localDateOnly(now)
                ? now
                : DateTime(plan.date.year, plan.date.month, plan.date.day, 12),
            onSave: (draft) async {
              if (!mounted ||
                  ref.read(authSessionProvider).value?.uid != uid ||
                  ref.read(authRepositoryProvider).currentUid != uid) {
                return false;
              }
              try {
                await repo.recordPlanMeal(uid, refreshed, draft);
                if (!mounted ||
                    ref.read(authSessionProvider).value?.uid != uid ||
                    ref.read(authRepositoryProvider).currentUid != uid) {
                  return false;
                }
                return true;
              } catch (error) {
                saveError = _failure(error);
                return false;
              }
            },
            saveErrorMessage: () => saveError ?? 'Chưa lưu được. Hãy thử lại.',
          ),
        ),
      );
    });
  }

  Future<void> suggest(List<PlannedMeal> existing) async {
    final uid = ref.read(authSessionProvider).value?.uid;
    final generation = _planSessionGeneration;
    if (uid == null || !_currentPlanSession(uid, generation)) return;
    final preferences = await openMealPlanAiWizard(context);
    if (preferences == null || !mounted || !_currentPlanSession(uid, generation)) {
      return;
    }
    final catalog = await ref.read(foodCatalogProvider.future);
    final profile = await ref
        .read(userProfileProvider.future)
        .timeout(const Duration(seconds: 15));
    if (profile == null) {
      throw const FormatException(
        'Chưa tải được hồ sơ và thực phẩm cần tránh. Hãy thử lại.',
      );
    }
    if (!_currentPlanSession(uid, generation)) return;
    final diet = _effectiveDiet(profile.personalization?['diet']);
    final avoidance = FoodAvoidance.fromText(
      profile.personalization?['avoidFoods'],
    );
    final targets = await ref.read(weeklyNutritionTargetsProvider(week).future);
    if (!mounted || !_currentPlanSession(uid, generation)) return;
    final suggestion = suggestMealPlan(
      start: week,
      catalog: catalog,
      existing: existing,
      targets: targets,
      diet: diet,
      avoidance: avoidance,
      goal: profile.healthGoal,
      preferences: preferences,
    );
    final drafts = suggestion.drafts;
    if (drafts.isEmpty) {
      setState(
        () => message =
            'Các bữa đã có kế hoạch hoặc kcal dự kiến đã đạt mục tiêu; không thêm bữa tự động.',
      );
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AccountBoundDialog(
        child: MealPlanSuggestionDialog(
          suggestion: suggestion,
          diet: diet,
          avoidance: avoidance,
          isCurrent: () => _currentPlanSession(uid, generation),
          onAdd: (draft) async {
            if (!_currentPlanSession(uid, generation)) {
              throw const FormatException('Phiên đăng nhập đã thay đổi.');
            }
            return ref
                .read(wellnessRepositoryProvider)
                .addSuggestedPlan(uid, draft);
          },
        ),
      ),
    );
  }

  Future<void> swapMeal(
    DateTime date,
    MealType type, {
    PlannedMeal? existing,
    double? targetKcal,
  }) async {
    final uid = ref.read(authSessionProvider).value?.uid;
    final generation = _planSessionGeneration;
    if (uid == null || !_currentPlanSession(uid, generation)) return;
    await act((_) async {
      final catalog = await ref.read(foodCatalogProvider.future);
      final profile = await ref
          .read(userProfileProvider.future)
          .timeout(const Duration(seconds: 15));
      if (profile == null || !_currentPlanSession(uid, generation)) return;
      final diet = _effectiveDiet(profile.personalization?['diet']);
      final avoidance = FoodAvoidance.fromText(
        profile.personalization?['avoidFoods'],
      );
      final strategy = GoalMealStrategy.forGoal(profile.healthGoal);
      final desiredKcal =
          existing?.totals.kcal ??
          (targetKcal == null ? null : targetKcal * (strategy.shares[type] ?? .25));
      final excludeIds = {
        for (final item in existing?.items ?? const <MealItemSnapshot>[])
          item.foodId,
      };
      final options = suggestMealSwapOptions(
        type: type,
        catalog: catalog,
        desiredKcal: desiredKcal,
        excludeFoodIds: excludeIds,
        diet: diet,
        avoidance: avoidance,
        goal: profile.healthGoal,
      );
      if (!mounted || !_currentPlanSession(uid, generation)) return;
      if (options.isEmpty) {
        setState(() => message = 'Chưa tìm thấy món thay thế phù hợp.');
        return;
      }
      final picked = await showModalBottomSheet<List<MealItemSnapshot>>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheetCtx) {
          final sheetTheme = Theme.of(sheetCtx);
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.72,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Đổi món · ${type.label}',
                      style: sheetTheme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strategy.badge,
                      style: sheetTheme.textTheme.bodySmall?.copyWith(
                        color: sheetTheme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: options.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final items = options[idx];
                          final primary = items.first;
                          final totals = sumNutritionTotals(
                            items.map((i) => i.nutrition),
                          );
                          return InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => Navigator.pop(sheetCtx, items),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: sheetTheme.brightness == Brightness.dark
                                    ? const Color(0xFF1A1E29)
                                    : const Color(0xFFF6F7FB),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                children: [
                                  FoodPhotoThumbnail(
                                    foodId: primary.foodId,
                                    foodName: primary.name,
                                    size: 48,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          primary.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: sheetTheme.textTheme.titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${snapshotQuantityLabel(primary)} · ${foodNumber(totals.kcal)} kcal · Đ ${foodNumber(totals.proteinG)}g · B ${foodNumber(totals.carbsG)}g · Bé ${foodNumber(totals.fatG)}g',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: sheetTheme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: sheetTheme
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(AppIcons.chevronRight, size: 18),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
      if (picked == null || !_currentPlanSession(uid, generation)) return;
      final draft = MealDraft(
        type: type,
        consumedAt: DateTime(date.year, date.month, date.day, switch (type) {
          MealType.breakfast => 7,
          MealType.lunch => 12,
          MealType.dinner => 18,
          MealType.snack => 15,
        }),
        items: picked,
        source: MealSource.manual,
      );
      await ref.read(wellnessRepositoryProvider).savePlan(uid, draft);
      if (mounted && _currentPlanSession(uid, generation)) {
        setState(() => message = 'Đã đổi món cho ${type.label}.');
      }
    });
  }

  static String _weekdayShort(DateTime d) => switch (d.weekday) {
    DateTime.monday => 'T2',
    DateTime.tuesday => 'T3',
    DateTime.wednesday => 'T4',
    DateTime.thursday => 'T5',
    DateTime.friday => 'T6',
    DateTime.saturday => 'T7',
    _ => 'CN',
  };

  static IconData _mealTypeIcon(MealType type) => switch (type) {
    MealType.breakfast => AppIcons.sun,
    MealType.lunch => AppIcons.utensils,
    MealType.dinner => AppIcons.moon,
    MealType.snack => AppIcons.bowlFood,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF171A24) : Colors.white;
    final subBg = isDark ? const Color(0xFF1F2433) : const Color(0xFFF3F5FA);
    final borderCol = isDark
        ? const Color(0xFF282D3D)
        : const Color(0xFFE6E8F0);
    final accent = isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C4DFF);

    final plans = ref.watch(plansProvider(week));
    final profile = ref.watch(userProfileProvider).value;
    final weeklyTargets = ref.watch(weeklyNutritionTargetsProvider(week)).value ??
        const <NutritionTarget>[];
    final strategy = GoalMealStrategy.forGoal(profile?.healthGoal);

    // Keep the auto-disposed catalog alive while opening/editing a plan.
    ref.watch(foodCatalogProvider);
    final now = localDateOnly(ref.watch(localClockProvider));
    final selectedDate = DateTime(
      week.year,
      week.month,
      week.day + _selectedDayIndex,
    );
    final selectedTarget = targetForDate(
      weeklyTargets,
      localDateKey(selectedDate),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        // 1. Wao-style Goal Banner Card
        Container(
          key: const ValueKey('goal-meal-strategy-card'),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(AppIcons.utensils, color: accent, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strategy.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            strategy.badge,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                strategy.summary,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final option in FoodDietPreference.values)
                    ChoiceChip(
                      key: ValueKey('meal-plan-diet-${option.name}'),
                      label: Text(option.label),
                      selected:
                          _effectiveDiet(profile?.personalization?['diet']) == option,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      selectedColor: accent.withValues(alpha: 0.16),
                      side: BorderSide(
                        color:
                            _effectiveDiet(profile?.personalization?['diet']) == option
                            ? accent
                            : borderCol,
                      ),
                      labelStyle: theme.textTheme.labelSmall?.copyWith(
                        color:
                            _effectiveDiet(profile?.personalization?['diet']) == option
                            ? accent
                            : theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: busy || suggesting
                          ? null
                          : (_) => setState(() => _dietOverride = option),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              plans.maybeWhen(
                data: (values) => FilledButton.icon(
                  key: const ValueKey('suggest-week-plan'),
                  onPressed: busy || suggesting
                      ? null
                      : () async {
                          final uid = ref.read(authSessionProvider).value?.uid;
                          final generation = _planSessionGeneration;
                          setState(() => suggesting = true);
                          try {
                            await suggest(values);
                          } catch (e) {
                            if (uid != null &&
                                _currentPlanSession(uid, generation)) {
                              setState(() => message = _failure(e));
                            }
                          } finally {
                            if (mounted) setState(() => suggesting = false);
                          }
                        },
                  icon: suggesting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(AppIcons.sparkles, size: 17),
                  label: Text(
                    suggesting
                        ? 'Đang tạo thực đơn…'
                        : 'Gợi ý thực đơn 7 ngày theo mục tiêu',
                  ),
                ),
                orElse: () => const SizedBox.shrink(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Week Navigation + 7-Day Horizontal Selector Strip (Wao style)
        Row(
          children: [
            IconButton(
              tooltip: '7 ngày trước',
              onPressed: busy || suggesting
                  ? null
                  : () => setState(
                      () => week = DateTime(week.year, week.month, week.day - 7),
                    ),
              icon: const Icon(AppIcons.chevronLeft),
            ),
            Expanded(
              child: Text(
                '${DateFormat('dd/MM').format(week)} – ${DateFormat('dd/MM').format(DateTime(week.year, week.month, week.day + 6))}',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: '7 ngày sau',
              onPressed: busy || suggesting
                  ? null
                  : () => setState(
                      () => week = DateTime(week.year, week.month, week.day + 7),
                    ),
              icon: const Icon(AppIcons.chevronRight),
            ),
          ],
        ),
        const SizedBox(height: 6),
        feedback(),
        plans.when(
          skipLoadingOnReload: false,
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: LinearProgressIndicator(),
          ),
          error: (_, _) => _problem(() => ref.invalidate(plansProvider(week))),
          data: (values) {
            final daily = values
                .where((p) => p.date == selectedDate)
                .toList();
            final dailyTotals = daily.isEmpty
                ? const NutritionTotals(kcal: 0, proteinG: 0, carbsG: 0, fatG: 0)
                : sumNutritionTotals(daily.map((p) => p.totals));
            final targetKcal = selectedTarget?.kcalTarget;
            final progress = targetKcal != null && targetKcal > 0
                ? (dailyTotals.kcal / targetKcal).clamp(0.0, 1.0)
                : 0.0;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 7-day pill strip
                Row(
                  children: [
                    for (var index = 0; index < 7; index++)
                      Expanded(
                        child: Builder(
                          builder: (_) {
                            final d = DateTime(
                              week.year,
                              week.month,
                              week.day + index,
                            );
                            final selected = index == _selectedDayIndex;
                            final hasMeals = values.any((p) => p.date == d);
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: InkWell(
                                key: ValueKey('meal-plan-day-$index'),
                                borderRadius: BorderRadius.circular(14),
                                onTap: () =>
                                    setState(() => _selectedDayIndex = index),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected ? accent : cardBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: selected ? accent : borderCol,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        _weekdayShort(d),
                                        maxLines: 1,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: selected
                                                  ? Colors.white
                                                  : theme.colorScheme
                                                        .onSurfaceVariant,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${d.day}',
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              color: selected
                                                  ? Colors.white
                                                  : theme.colorScheme.onSurface,
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                      const SizedBox(height: 3),
                                      Container(
                                        width: 5,
                                        height: 5,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: hasMeals
                                              ? (selected
                                                    ? Colors.white
                                                    : const Color(0xFF10B981))
                                              : Colors.transparent,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // 3. Selected Day Summary Card (Wao Calorie + Macro Bar)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            DateFormat('EEEE, dd/MM', 'vi')
                                .format(selectedDate),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            targetKcal != null
                                ? '${foodNumber(dailyTotals.kcal)} / ${foodNumber(targetKcal)} kcal'
                                : '${foodNumber(dailyTotals.kcal)} kcal dự kiến',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: daily.isEmpty ? 0 : progress,
                          minHeight: 7,
                          color: accent,
                          backgroundColor: subBg,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _PlanMacroChip(
                              icon: AppIcons.zapFill,
                              color: JournalMacroColors.protein(theme.brightness),
                              label: 'Đạm',
                              value: '${foodNumber(dailyTotals.proteinG)}g',
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _PlanMacroChip(
                              icon: AppIcons.wheatFill,
                              color: JournalMacroColors.carbs(theme.brightness),
                              label: 'Đường bột',
                              value: '${foodNumber(dailyTotals.carbsG)}g',
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _PlanMacroChip(
                              icon: AppIcons.dropFill,
                              color: JournalMacroColors.fat(theme.brightness),
                              label: 'Chất béo',
                              value: '${foodNumber(dailyTotals.fatG)}g',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 4. 4 Meal Slot Cards for Selected Day
                for (final type in MealType.values)
                  Builder(
                    builder: (_) {
                      final plan = daily
                          .where((p) => p.type == type)
                          .firstOrNull;
                      final logged = plan?.loggedMealId != null;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: borderCol),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: subBg,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    _mealTypeIcon(type),
                                    size: 17,
                                    color: accent,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        type.label,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                      if (plan != null)
                                        Text(
                                          '${foodNumber(plan.totals.kcal)} kcal · Đ ${foodNumber(plan.totals.proteinG)}g · B ${foodNumber(plan.totals.carbsG)}g · Bé ${foodNumber(plan.totals.fatG)}g',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: theme.colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                        ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Chỉnh kế hoạch',
                                  icon: const Icon(AppIcons.squarePen, size: 18),
                                  onPressed: busy || suggesting || logged
                                      ? null
                                      : () => edit(
                                          selectedDate,
                                          type,
                                          existing: plan,
                                        ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (plan == null)
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Chưa có món cho ${type.label.toLowerCase()}.',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: busy || suggesting
                                        ? null
                                        : () => swapMeal(
                                            selectedDate,
                                            type,
                                            targetKcal: targetKcal,
                                          ),
                                    icon: const Icon(
                                      AppIcons.sparkles,
                                      size: 15,
                                    ),
                                    label: const Text('Gợi ý món'),
                                  ),
                                ],
                              )
                            else ...[
                              for (final item in plan.items)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    children: [
                                      FoodPhotoThumbnail(
                                        foodId: item.foodId,
                                        foodName: item.name,
                                        size: 46,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.name,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            Text(
                                              '${snapshotQuantityLabel(item)} · ${foodNumber(item.nutrition.kcal)} kcal',
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    color: theme.colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  if (!logged)
                                    TextButton.icon(
                                      onPressed: busy || suggesting
                                          ? null
                                          : () => swapMeal(
                                              selectedDate,
                                              type,
                                              existing: plan,
                                              targetKcal: targetKcal,
                                            ),
                                      icon: const Icon(
                                        AppIcons.refreshCw,
                                        size: 15,
                                      ),
                                      label: const Text('Đổi món'),
                                    ),
                                  if (!selectedDate.isAfter(now))
                                    TextButton(
                                      onPressed: busy || suggesting
                                          ? null
                                          : () => log(plan),
                                      child: Text(
                                        logged
                                            ? 'Đã ghi · Kiểm tra'
                                            : 'Xác nhận đã ăn',
                                      ),
                                    ),
                                  TextButton(
                                    onPressed: busy || suggesting
                                        ? null
                                        : () => remove(plan),
                                    child: const Text('Xóa kế hoạch'),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                Text(
                  'Chỉ bữa bạn bấm "Xác nhận đã ăn" mới được ghi vào Nhật ký dinh dưỡng.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            );
          },
        ),
      ],
      ),
    );
  }
}

class _PlanMacroChip extends StatelessWidget {
  const _PlanMacroChip({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1F2433) : const Color(0xFFF3F5FA),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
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
                    fontSize: 10.5,
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class PlanMealDialog extends StatefulWidget {
  const PlanMealDialog({
    required this.date,
    required this.type,
    required this.catalog,
    required this.items,
    this.onSave,
    this.initialDiet = FoodDietPreference.general,
    this.avoidance = const FoodAvoidance.none(),
    super.key,
  });
  final DateTime date;
  final MealType type;
  final List<FoodCatalogItem> catalog;
  final List<MealItemSnapshot> items;
  final Future<bool> Function(MealDraft)? onSave;
  final FoodDietPreference initialDiet;
  final FoodAvoidance avoidance;
  @override
  State<PlanMealDialog> createState() => _PlanMealDialogState();
}

class _PlanMealDialogState extends State<PlanMealDialog>
    with ConfirmedSave<MealDraft, PlanMealDialog> {
  late final List<MealItemSnapshot> items = [...widget.items];
  late final String _openedItems;
  @override
  void initState() {
    super.initState();
    _openedItems = _itemValues;
  }

  String get _itemValues =>
      jsonEncode(items.map((i) => i.toCompactData()).toList());
  @override
  bool get hasUnsavedChanges => _itemValues != _openedItems;
  String search = '';
  late FoodDietPreference diet = widget.initialDiet;
  @override
  Widget build(BuildContext context) => guardSave(
    Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: MediaQuery.textScalerOf(
            context,
          ).scale(kToolbarHeight).clamp(kToolbarHeight, double.infinity),
          title: Text(
            'Kế hoạch ${widget.type.label.toLowerCase()}',
            maxLines: 2,
          ),
          leading: IconButton(
            tooltip: 'Đóng',
            onPressed: saving ? null : requestClose,
            icon: const Icon(AppIcons.x),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              key: const ValueKey('save-meal-plan'),
              onPressed:
                  saving ||
                      items.isEmpty ||
                      widget.avoidance
                          .flaggedSnapshots(items, widget.catalog)
                          .isNotEmpty
                  ? null
                  : () => saveDraft(
                      MealDraft(
                        type: widget.type,
                        consumedAt: DateTime(
                          widget.date.year,
                          widget.date.month,
                          widget.date.day,
                          12,
                        ),
                        items: List.unmodifiable(items),
                        source: MealSource.manual,
                      ),
                      widget.onSave,
                    ),
              child: Text(saving ? 'Đang chờ xác nhận' : 'Lưu kế hoạch'),
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SizedBox(height: 8),
            saveFeedback(),
            if (widget.avoidance.isActive)
              Text('Đang tránh: ${widget.avoidance.label}'),
            if (widget.avoidance
                .flaggedSnapshots(items, widget.catalog)
                .isNotEmpty)
              const Text(
                'Có món chứa thực phẩm cần tránh hoặc chưa rõ thành phần. Hãy bỏ hoặc thay món đó trước khi lưu kế hoạch.',
              ),
            FoodDietFilter(
              value: diet,
              onChanged: saving
                  ? null
                  : (value) => setState(() => diet = value),
            ),
            const SizedBox(height: 12),
            for (final entry in items.indexed)
              ListTile(
                title: Text(entry.$2.name),
                subtitle: Text(snapshotQuantityLabel(entry.$2)),
                onTap: () async {
                  final quantity = await askSnapshotQuantity(context, entry.$2);
                  if (quantity != null && mounted) {
                    setState(
                      () => items[entry.$1] = entry.$2.withQuantity(quantity),
                    );
                  }
                },
                trailing: IconButton(
                  tooltip: 'Bỏ món',
                  icon: const Icon(AppIcons.x),
                  onPressed: () => setState(() => items.removeAt(entry.$1)),
                ),
              ),
            TextField(
              key: const ValueKey('plan-food-search'),
              decoration: const InputDecoration(
                labelText: 'Tìm món Việt / tên không dấu',
              ),
              onChanged: (value) => setState(() => search = value),
            ),
            for (final food in searchFoodCatalog(
              widget.catalog
                  .where(
                    (food) =>
                        diet.allows(food) && widget.avoidance.allows(food),
                  )
                  .toList(),
              search,
            ).where((f) => f.hasNutritionData).take(25))
              ListTile(
                title: Text(food.name),
                subtitle: Text(
                  '${foodNumber(food.nutritionPer100g.kcal)} kcal / 100 g',
                ),
                trailing: const Icon(AppIcons.plus),
                onTap: items.length >= 5
                    ? null
                    : () async {
                        final grams = await askFoodGrams(
                          context,
                          food: food,
                          initial: food.hasValidServing
                              ? food.servingGrams!
                              : food.defaultServingGrams,
                        );
                        if (grams != null && mounted) {
                          setState(
                            () => items.add(
                              MealItemSnapshot.fromCatalog(food, grams),
                            ),
                          );
                        }
                      },
              ),
          ],
        ),
      ),
    ),
  );
}
