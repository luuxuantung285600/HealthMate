import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/gemini_ai_client.dart';
import '../../auth/providers/auth_providers.dart';
import '../../nutrition/providers/nutrition_providers.dart';
import '../data/chat_assistant.dart';
import '../data/cloudflare_chat_assistant.dart';
import '../data/gemini_chat_assistant.dart';
import '../domain/chat_data_reader.dart';
import '../models/assistant_request.dart';
import '../models/chat_models.dart';
import 'chat_providers.dart';

// Cloudflare Worker gateway URL; defaults to the live worker so plain
// `flutter run` works without extra --dart-define flags, while still allowing
// explicit overrides (including empty string) via --dart-define.
final chatApiEndpointProvider = Provider<String>(
  (ref) => const String.fromEnvironment(
    'HEALTHMATE_CHAT_API_URL',
    defaultValue: 'https://healthmate-chat-api.healthmate-chat-api.workers.dev/v1/chat',
  ),
);

final flexibleChatAvailableProvider = Provider<bool>(
  (ref) =>
      ref.watch(chatApiEndpointProvider).isNotEmpty ||
      GeminiAiClient.isAvailable,
);

final chatAssistantProvider = Provider<ChatAssistant>((ref) {
  final endpoint = ref.watch(chatApiEndpointProvider);
  if (endpoint.isEmpty) {
    return const GeminiChatAssistant();
  }
  final cloudflare = CloudflareChatAssistant(
    endpoint: Uri.parse(endpoint),
    credentials: (expectedUid) async {
      void check() {
        if (!ref.mounted ||
            ref.read(authSessionProvider).value?.uid != expectedUid ||
            FirebaseAuth.instance.currentUser?.uid != expectedUid) {
          throw const ChatFailure('Phiên đăng nhập đã thay đổi.');
        }
      }

      check();
      final user = FirebaseAuth.instance.currentUser!;
      final idToken = await user.getIdToken();
      check();
      final appCheck = await FirebaseAppCheck.instance
          .getToken()
          .timeout(const Duration(seconds: 4));
      check();
      if (idToken == null || appCheck == null) {
        throw const ChatFailure('Chưa lấy được token bảo vệ ứng dụng.');
      }
      return ChatApiCredentials(idToken, appCheck);
    },
  );
  if (!GeminiAiClient.isAvailable) return cloudflare;
  return _FallbackChatAssistant(
    primary: cloudflare,
    fallback: const GeminiChatAssistant(),
  );
});

class _FallbackChatAssistant implements ChatAssistant {
  const _FallbackChatAssistant({
    required this.primary,
    required this.fallback,
  });

  final ChatAssistant primary;
  final ChatAssistant fallback;

  @override
  Stream<String> reply(
    AssistantConversation conversation, {
    required String uid,
    required bool Function() isCurrent,
    required Future<List<ChatDataResult>> Function(List<ChatDataRequest>)
    readData,
  }) async* {
    var emitted = false;
    try {
      await for (final chunk in primary.reply(
        conversation,
        uid: uid,
        isCurrent: isCurrent,
        readData: readData,
      )) {
        emitted = true;
        yield chunk;
      }
    } catch (_) {
      if (emitted || !isCurrent()) rethrow;
      yield* fallback.reply(
        conversation,
        uid: uid,
        isCurrent: isCurrent,
        readData: readData,
      );
    }
  }
}

final chatDataReaderProvider = Provider<ChatDataReader>(
  (ref) => ChatDataReader(
    personal: ref.watch(personalChatContextProvider),
    loadCatalog: () => ref.read(foodCatalogProvider.future),
  ),
);
