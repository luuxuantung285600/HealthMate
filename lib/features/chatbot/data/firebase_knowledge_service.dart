import 'package:flutter/foundation.dart';

import '../../../core/config/gemini_ai_client.dart';
import '../models/chat_models.dart';
import 'knowledge_service.dart';

class FirebaseKnowledgeService implements KnowledgeService {
  FirebaseKnowledgeService();

  static const _systemPrompt =
      'Bạn là chuyên gia hướng dẫn dinh dưỡng phổ thông của HealthMate. '
      'Giải thích ngắn gọn, dễ hiểu bằng tiếng Việt (khoảng 150–300 từ), '
      'tập trung vào thói quen ăn uống cân bằng và thực tế tại Việt Nam. '
      'Không chẩn đoán bệnh hay thay thế tư vấn y tế.';

  @override
  Stream<String> explain(KnowledgeTopic topic) async* {
    if (GeminiAiClient.apiKey.isEmpty &&
        (kIsWeb || defaultTargetPlatform != TargetPlatform.android)) {
      throw const ChatFailure(
        'AI hiện hỗ trợ bản Android có App Check. Bạn vẫn có thể tra cứu nhật ký tại đây.',
      );
    }
    if (!GeminiAiClient.isAvailable) {
      throw const ChatFailure(
        'Kiến thức AI trực tiếp đang tạm dừng để cấu hình bảo vệ hạn mức. Bạn có thể dùng chat AI đã cấu hình hoặc tra cứu nhật ký.',
      );
    }
    try {
      var emitted = false;
      await for (final chunk in GeminiAiClient.streamText(
        model: GeminiAiClient.chatModel,
        systemPrompt: _systemPrompt,
        userPrompt: 'Hãy giải thích chủ đề: ${topic.label}',
      )) {
        emitted = true;
        yield chunk;
      }
      if (!emitted) {
        throw const ChatFailure('Chưa nhận được nội dung từ AI. Hãy thử lại.');
      }
    } on ChatFailure {
      rethrow;
    } catch (_) {
      throw const ChatFailure(
        'Chưa thể tải kiến thức AI lúc này. Kiểm tra kết nối hoặc cấu hình Gemini.',
      );
    }
  }
}
