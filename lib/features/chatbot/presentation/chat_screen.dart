import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/config/app_feature_flags.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/local_date_key.dart';
import '../../../shared/providers/local_clock_provider.dart';
import '../../auth/providers/auth_providers.dart';
import '../domain/chat_request.dart';
import '../models/chat_models.dart';
import '../providers/assistant_providers.dart';
import '../providers/chat_providers.dart';

class ChatScreen extends ConsumerWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(appFeatureFlagsProvider).chatbotEnabled) {
      return const SizedBox.shrink();
    }
    if (!TickerMode.valuesOf(context).enabled) return const SizedBox.shrink();
    final uid = ref.watch(
      authSessionProvider.select((session) => session.value?.uid),
    );
    if (uid == null) return const SizedBox.shrink();
    return _ChatBody(key: ValueKey(uid));
  }
}

class _ChatBody extends ConsumerStatefulWidget {
  const _ChatBody({super.key});

  @override
  ConsumerState<_ChatBody> createState() => _ChatBodyState();
}

class _ChatBodyState extends ConsumerState<_ChatBody> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  late DateTime _date;
  bool _aiDisclosureAccepted = false;
  bool _assistantConsent = false;
  bool _localOnly = false;
  bool _scrollScheduled = false;

  void _showLatest() {
    if (_scrollScheduled) return;
    _scrollScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollScheduled = false;
      if (mounted && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _date = localDateOnly(ref.read(currentLocalTimeProvider)());
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send({
    String? text,
    KnowledgeTopic? topic,
    bool quickLookup = false,
  }) async {
    final original = _input.text;
    final question = topic?.label ?? text ?? original;
    final flexible =
        ref.read(flexibleChatAvailableProvider) && !_localOnly && !quickLookup;
    if (question.trim().isEmpty) return;
    if (flexible && !_assistantConsent) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Chat AI'),
          content: const SingleChildScrollView(
            child: Text(
              'Câu hỏi, tối đa 3 lượt chat gần nhất và số liệu liên quan (bữa ăn, mục tiêu, nước, '
              'vận động, cân nặng) được gửi đến Cloudflare Workers AI để trả lời.\n\n'
              'App không lấy toàn bộ hồ sơ. Đừng nhập thông tin nhận dạng hoặc hồ sơ bệnh án. '
              'Cloudflare công bố không dùng nội dung để huấn luyện; có ngoại lệ lưu giữ theo pháp luật/an toàn. '
              'Hội thoại lưu riêng trong HealthMate.\n\n'
              'AI có thể sai, không thay tư vấn y tế. Chọn Tra cứu nhật ký để không gửi AI.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Để sau'),
            ),
            FilledButton(
              key: const ValueKey('chat-accept-assistant'),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Đồng ý'),
            ),
          ],
        ),
      );
      if (!mounted || accepted != true) return;
      _assistantConsent = true;
    }
    final resolvedTopic =
        topic ??
        planChatRequest(
          question,
          _date,
          ref.read(currentLocalTimeProvider)(),
        ).topic;
    if (!flexible &&
        !_localOnly &&
        resolvedTopic != null &&
        !_aiDisclosureAccepted) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Kiến thức chung từ AI'),
          content: SingleChildScrollView(
            child: Text(
              'Chủ đề gửi: ${resolvedTopic.label}\n\n'
              'Chỉ câu hỏi chung chuẩn hóa theo chủ đề được gửi đến dịch vụ AI của Google. '
              'Không gửi nội dung tự nhập, hồ sơ, nhật ký hay lịch sử hội thoại. '
              'Dịch vụ miễn phí có thể dùng câu hỏi và câu trả lời để cải thiện '
              'sản phẩm, có thể có người đánh giá nội dung.\n\n'
              'Câu trả lời AI có thể sai, chỉ cung cấp kiến thức chung và không '
              'thay thế tư vấn y tế. Hội thoại được lưu trong tài khoản HealthMate.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Để sau'),
            ),
            FilledButton(
              key: const ValueKey('chat-accept-ai'),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Tiếp tục'),
            ),
          ],
        ),
      );
      if (!mounted || accepted != true) return;
      _aiDisclosureAccepted = true;
    }
    final saved = await ref
        .read(chatControllerProvider.notifier)
        .send(
          question,
          _date,
          topic: topic,
          allowKnowledge: _aiDisclosureAccepted,
          allowAssistant: _assistantConsent,
          localOnly: _localOnly || quickLookup,
        );
    if (!mounted) return;
    if (saved && topic == null && text == null && _input.text == original) {
      _input.clear();
    }
    _showLatest();
  }

  Future<void> _chooseDate() async {
    final now = ref.read(currentLocalTimeProvider)();
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: localDateOnly(now),
    );
    if (date != null && mounted) {
      ref.read(chatControllerProvider.notifier).resetQuestionContext();
      setState(() => _date = date);
    }
  }

  void _openKnowledgeSheet(bool enabled) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Kiến thức chung từ AI',
              style: Theme.of(
                sheetContext,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final topic in KnowledgeTopic.values)
              ListTile(
                key: ValueKey('chat-topic-${topic.name}'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(AppIcons.sparkles, size: 20),
                title: Text(topic.label),
                onTap: enabled
                    ? () {
                        Navigator.pop(sheetContext);
                        _send(topic: topic);
                      }
                    : null,
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(chatControllerProvider, (previous, next) {
      final nearBottom =
          !_scroll.hasClients || _scroll.position.extentAfter < 100;
      if (previous?.pendingQuestion != next.pendingQuestion ||
          previous?.messages.length != next.messages.length ||
          (nearBottom && previous?.preview != next.preview)) {
        _showLatest();
      }
    });
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final chat = ref.watch(chatControllerProvider);
    final controller = ref.read(chatControllerProvider.notifier);
    final enabled = !chat.busy && !chat.full && !chat.pendingSave;
    final flexible = ref.watch(flexibleChatAvailableProvider);
    final isEmpty = chat.messages.isEmpty && chat.pendingQuestion.isEmpty;

    final quickPrompts = [
      (
        label: 'Tóm tắt ngày đã chọn',
        icon: AppIcons.fileText,
        color: const Color(0xFFEC4899),
      ),
      (
        label: 'Kcal đã ghi',
        icon: AppIcons.flame,
        color: const Color(0xFF14B8A6),
      ),
      (
        label: 'Nước đã ghi',
        icon: AppIcons.droplet,
        color: const Color(0xFFA855F7),
      ),
      (
        label: 'Tóm tắt tuần này',
        icon: AppIcons.trendingUp,
        color: const Color(0xFF6366F1),
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.48, 1.0],
          colors: isDark
              ? const [
                  Color(0xFF100E1B),
                  Color(0xFF1A132B),
                  Color(0xFF0E1320),
                ]
              : const [
                  Color(0xFFF3EEFF),
                  Color(0xFFFCF3FA),
                  Color(0xFFF3F5FF),
                ],
        ),
      ),
      child: SafeArea(
        bottom: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Clean top bar matching reference 100%: ✨ Title + single circular ... menu
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 16, 8),
              child: Row(
                children: [
                  Icon(
                    AppIcons.sparkles,
                    size: 24,
                    color: isDark ? Colors.white : const Color(0xFF141418),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'HealthMate AI',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : const Color(0xFF141418),
                      ),
                    ),
                  ),
                  Material(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.1)
                        : Colors.white,
                    shape: const CircleBorder(),
                    elevation: isDark ? 0 : 1,
                    shadowColor: Colors.black.withValues(alpha: 0.08),
                    clipBehavior: Clip.antiAlias,
                    child: PopupMenuButton<String>(
                      key: const ValueKey('chat-history'),
                      tooltip: 'Tùy chọn & lịch sử',
                      enabled: !chat.busy,
                      onSelected: (value) {
                        if (value == '__new__') {
                          controller.newSession();
                        } else if (value == '__date__') {
                          _chooseDate();
                        } else if (value == '__local__') {
                          setState(() => _localOnly = !_localOnly);
                        } else if (value == '__knowledge__') {
                          _openKnowledgeSheet(enabled);
                        } else if (value == '__refresh__') {
                          controller.loadSessions();
                        } else {
                          controller.openSession(value);
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          key: ValueKey('chat-new'),
                          value: '__new__',
                          child: Text('Cuộc trò chuyện mới'),
                        ),
                        PopupMenuItem(
                          key: const ValueKey('chat-date'),
                          value: '__date__',
                          child: Text(
                            'Ngày tra cứu: ${DateFormat('dd/MM/yyyy').format(_date)}',
                          ),
                        ),
                        if (flexible)
                          PopupMenuItem(
                            key: const ValueKey('chat-local-only'),
                            value: '__local__',
                            child: Text(
                              _localOnly
                                  ? '✓ Chỉ tra cứu nhật ký'
                                  : 'Chỉ tra cứu nhật ký (không gửi AI)',
                            ),
                          ),
                        if (!flexible)
                          const PopupMenuItem(
                            value: '__knowledge__',
                            child: Text('Kiến thức chung từ AI'),
                          ),
                        const PopupMenuDivider(),
                        const PopupMenuItem(
                          value: '__refresh__',
                          child: Text('Tải lại lịch sử'),
                        ),
                        for (final session in chat.sessions)
                          PopupMenuItem(
                            value: session.id,
                            child: Text(
                              '${DateFormat('dd/MM HH:mm').format(session.updatedAt.toLocal())} · ${session.messageCount ~/ 2} lượt',
                            ),
                          ),
                      ],
                      icon: Icon(
                        AppIcons.ellipsis,
                        color: isDark ? Colors.white : const Color(0xFF141418),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Center area: pure floating 3D glass orb when empty, messages list when chatting
            Expanded(
              child: isEmpty
                  ? LayoutBuilder(
                      builder: (context, constraints) {
                        final orbSize = (constraints.maxHeight - 24).clamp(
                          88.0,
                          210.0,
                        );
                        return SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight,
                            ),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Image.asset(
                                    'assets/design/ai_orb.png',
                                    width: orbSize,
                                    height: orbSize,
                                    fit: BoxFit.contain,
                                  ),
                                  if (chat.phase == ChatPhase.loading) ...[
                                    const SizedBox(height: 16),
                                    const SizedBox(
                                      width: 120,
                                      child: LinearProgressIndicator(),
                                    ),
                                  ],
                                  if (chat.error != null) ...[
                                    const SizedBox(height: 12),
                                    Text(
                                      chat.error!,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: scheme.error),
                                    ),
                                    if (chat.canRetry)
                                      TextButton(
                                        key: const ValueKey('chat-retry'),
                                        onPressed: chat.busy
                                            ? null
                                            : controller.retry,
                                        child: const Text('Thử lại'),
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    )
                  : ListView(
                      key: const ValueKey('chat-messages'),
                      controller: _scroll,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      children: [
                        if (chat.phase == ChatPhase.loading)
                          const LinearProgressIndicator(),
                        for (final message in chat.messages)
                          _Bubble(
                            text: message.text,
                            isUser: message.isUser,
                            source: message.source,
                          ),
                        if (chat.pendingQuestion.isNotEmpty) ...[
                          _Bubble(
                            text: chat.pendingQuestion,
                            isUser: true,
                            source: ChatSource.help,
                          ),
                          if (chat.preview.isNotEmpty)
                            _Bubble(
                              text: chat.preview,
                              isUser: false,
                              source: ChatSource.help,
                              pending: true,
                            ),
                        ],
                        if (chat.phase == ChatPhase.answering)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 6),
                            child: Text('Đang chuẩn bị câu trả lời…'),
                          ),
                        if (chat.phase == ChatPhase.saving)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 6),
                            child: Text('Đang lưu hội thoại…'),
                          ),
                        if (chat.error != null)
                          Semantics(
                            liveRegion: true,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    chat.error!,
                                    style: TextStyle(color: scheme.error),
                                  ),
                                  if (chat.canRetry)
                                    TextButton(
                                      key: const ValueKey('chat-retry'),
                                      onPressed: chat.busy
                                          ? null
                                          : controller.retry,
                                      child: const Text('Thử lại'),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        if (chat.full)
                          const Text(
                            'Đã đủ ${ChatLimits.turnsPerSession} lượt. Mở menu … để tạo cuộc trò chuyện mới.',
                          ),
                        const SizedBox(height: 12),
                      ],
                    ),
            ),
            if (chat.phase == ChatPhase.answering)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const ValueKey('chat-cancel'),
                    onPressed: controller.cancel,
                    icon: const Icon(AppIcons.circleStop),
                    label: const Text('Dừng nhận'),
                  ),
                ),
              ),
            // Horizontal white suggestion pills right above input (100% reference match)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Row(
                children: [
                  for (var i = 0; i < quickPrompts.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.09)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: isDark
                            ? null
                            : [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.04),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(24),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: enabled
                              ? () => _send(
                                  text: quickPrompts[i].label,
                                  quickLookup: true,
                                )
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: quickPrompts[i].color.withValues(
                                      alpha: isDark ? 0.22 : 0.12,
                                    ),
                                  ),
                                  child: Icon(
                                    quickPrompts[i].icon,
                                    size: 14,
                                    color: quickPrompts[i].color,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  quickPrompts[i].label,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w500,
                                    color: isDark
                                        ? Colors.white
                                        : const Color(0xFF1E1E24),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // Pill input + pastel iridescent circular Send button (100% reference match)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.09)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: isDark
                            ? null
                            : [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.045),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                      ),
                      child: TextField(
                        key: const ValueKey('chat-input'),
                        controller: _input,
                        enabled: enabled,
                        minLines: 1,
                        maxLines: 3,
                        maxLength: ChatLimits.inputCharacters,
                        textInputAction: TextInputAction.send,
                        onSubmitted: enabled ? (_) => _send() : null,
                        decoration: InputDecoration(
                          hintText: 'Hỏi điều gì đó..',
                          hintStyle: theme.textTheme.bodyMedium?.copyWith(
                            color: isDark
                                ? Colors.white54
                                : const Color(0xFF3F3F46),
                            fontWeight: FontWeight.w500,
                          ),
                          counterText: '',
                          filled: false,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 15,
                          ),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Semantics(
                    button: true,
                    label: 'Gửi tin nhắn',
                    child: Material(
                      color: Colors.transparent,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: Ink(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: enabled
                              ? const LinearGradient(
                                  begin: Alignment.bottomLeft,
                                  end: Alignment.topRight,
                                  colors: [
                                    Color(0xFFBFA8FF),
                                    Color(0xFFF6A7D8),
                                    Color(0xFFFFB5A7),
                                  ],
                                )
                              : LinearGradient(
                                  colors: [
                                    scheme.surfaceContainerHighest,
                                    scheme.surfaceContainerHighest,
                                  ],
                                ),
                        ),
                        child: InkWell(
                          key: const ValueKey('chat-send'),
                          onTap: enabled ? () => _send() : null,
                          child: const Icon(
                            AppIcons.send,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.text,
    required this.isUser,
    required this.source,
    this.pending = false,
  });
  final String text;
  final bool isUser;
  final ChatSource source;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUser
              ? (isDark ? const Color(0xFF3B2860) : const Color(0xFFEDE9FE))
              : (isDark
                    ? Colors.white.withValues(alpha: 0.09)
                    : Colors.white.withValues(alpha: 0.94)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isUser
                  ? 'Bạn'
                  : pending
                  ? 'Bản tạm · chưa lưu'
                  : switch (source) {
                      ChatSource.journal => 'Từ nhật ký · tính tại ứng dụng',
                      ChatSource.ai => 'AI · thông tin tham khảo',
                      ChatSource.help => 'HealthMate',
                    },
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(text, style: TextStyle(color: colors.onSurface)),
          ],
        ),
      ),
    );
  }
}
