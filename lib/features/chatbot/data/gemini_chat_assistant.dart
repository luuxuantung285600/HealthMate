import 'dart:async';
import 'dart:convert';

import '../../../core/config/gemini_ai_client.dart';
import '../models/assistant_request.dart';
import '../models/chat_models.dart';
import 'chat_assistant.dart';

/// Two-phase Gemini ChatAssistant preserving the exact privacy & RAG boundary:
/// Phase 1 plans bounded local data reads (no UID/email sent);
/// Phase 2 answers in Vietnamese using only verified HealthMate read results.
class GeminiChatAssistant implements ChatAssistant {
  const GeminiChatAssistant();

  static const _plannerSystemPrompt =
      'Bạn là bộ lập kế hoạch truy vấn dữ liệu cho ứng dụng sức khỏe HealthMate. '
      'Chỉ trả về một đối tượng JSON duy nhất theo dạng {"requests":[...]} (tối đa 3 phần tử). '
      'Mỗi phần tử trong "requests" chỉ được thuộc 1 trong các loại sau:\n'
      '- {"kind":"nutrition","startDate":"YYYY-MM-DD","endDate":"YYYY-MM-DD"} (tối đa 7 ngày tính tới today)\n'
      '- {"kind":"remaining","startDate":"YYYY-MM-DD","endDate":"YYYY-MM-DD"}\n'
      '- {"kind":"water","startDate":"YYYY-MM-DD","endDate":"YYYY-MM-DD"}\n'
      '- {"kind":"activity","startDate":"YYYY-MM-DD","endDate":"YYYY-MM-DD"}\n'
      '- {"kind":"weight","startDate":"YYYY-MM-DD","endDate":"YYYY-MM-DD"}\n'
      '- {"kind":"foods","query":"tên món","grams":100} (grams từ 10 đến 1000)\n'
      'Nếu câu hỏi chỉ là kiến thức chung về dinh dưỡng/lối sống và không cần đọc nhật ký cá nhân, trả {"requests":[]}.';

  static const _answerSystemPrompt =
      'Bạn là HealthMate AI — trợ lý dinh dưỡng và thói quen lành mạnh thân thiện, ngắn gọn bằng tiếng Việt. '
      'Quy tắc bắt buộc:\n'
      '1. Nếu có dữ liệu tra cứu từ HealthMate được cung cấp, chỉ dùng đúng con số đó, tuyệt đối không tự bịa số kcal/cân nặng/nước uống.\n'
      '2. Nếu nhật ký chưa có dữ liệu, nói rõ là chưa ghi nhận và gợi ý cách ghi nhẹ nhàng.\n'
      '3. Chỉ chia sẻ thông tin tham khảo về dinh dưỡng và vận động, không chẩn đoán bệnh hay kê đơn điều trị.\n'
      '4. Trả lời súc tích, rõ ràng, dễ đọc (dùng gạch đầu dòng ngắn khi liệt kê, dưới 3000 ký tự).';

  @override
  Stream<String> reply(
    AssistantConversation conversation, {
    required String uid,
    required bool Function() isCurrent,
    required Future<List<ChatDataResult>> Function(List<ChatDataRequest>)
    readData,
  }) async* {
    void check() {
      if (!isCurrent()) throw const ChatFailure('Phiên yêu cầu đã kết thúc.');
    }

    try {
      check();
      List<ChatDataRequest> requests = const [];
      try {
        final planBody = conversation.body('plan');
        final planJson = await GeminiAiClient.generateText(
          model: GeminiAiClient.chatModel,
          systemPrompt: _plannerSystemPrompt,
          userPrompt: jsonEncode(planBody),
          responseMimeType: 'application/json',
        );
        check();

        if (planJson.trim().isNotEmpty) {
          final decoded = jsonDecode(planJson);
          if (decoded is Map<String, dynamic> && decoded['requests'] is List) {
            final rawList = (decoded['requests'] as List).take(3);
            requests = [
              for (final item in rawList)
                ChatDataRequest.parse(item, conversation.today),
            ];
          }
        }
      } on ChatFailure {
        rethrow;
      } catch (_) {
        // If Phase 1 planning fails (e.g., schema/JSON mode unsupported),
        // continue to Phase 2 so general chat still responds.
        requests = const [];
      }

      final results = requests.isEmpty
          ? const <ChatDataResult>[]
          : await readData(requests);
      check();

      final answerPayload = {
        ...conversation.body('answer'),
        if (results.isNotEmpty)
          'results': [for (final r in results) r.toJson()],
      };

      var totalLength = 0;
      await for (final chunk in GeminiAiClient.streamText(
        model: GeminiAiClient.chatModel,
        systemPrompt: _answerSystemPrompt,
        userPrompt: jsonEncode(answerPayload),
      )) {
        check();
        totalLength += chunk.length;
        if (totalLength > 3500) break;
        yield chunk;
      }

      if (totalLength == 0) {
        throw const ChatFailure('AI chưa trả câu trả lời. Hãy thử lại.');
      }

      if (results.isNotEmpty) {
        final facts = results.map((r) => r.text).join('\n\n');
        if (facts.length <= 2100 && totalLength + facts.length < 3800) {
          yield '\n\nSố liệu tra cứu từ HealthMate:\n$facts';
        }
      }
    } on ChatFailure {
      rethrow;
    } catch (error) {
      final text = error.toString().toLowerCase();
      if (text.contains('429') ||
          text.contains('quota') ||
          text.contains('resource_exhausted')) {
        throw const ChatFailure(
          'AI đã chạm giới hạn lượt miễn phí tạm thời. Hãy thử lại sau ít phút.',
        );
      }
      if (text.contains('app check') ||
          text.contains('appcheck') ||
          text.contains('401') ||
          text.contains('403') ||
          text.contains('404') ||
          text.contains('unauthenticated') ||
          text.contains('permission') ||
          text.contains('api key') ||
          text.contains('not enabled') ||
          text.contains('has not been used') ||
          text.contains('developer_error')) {
        throw const ChatFailure(
          'Chưa xác thực được dịch vụ AI (App Check / Gemini API). Hãy chạy bằng tool/run_android.ps1 hoặc truyền --dart-define=GEMINI_API_KEY=...',
        );
      }
      throw const ChatFailure(
        'Chưa thể kết nối tới dịch vụ AI. Kiểm tra mạng rồi thử lại.',
      );
    }
  }
}
