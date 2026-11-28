import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;

/// Unified Gemini AI transport supporting both:
/// 1. Direct Google AI Studio API key (`--dart-define=GEMINI_API_KEY=...`)
///    for instant cross-platform dev/testing (Web, Android, Windows, iOS).
/// 2. Firebase AI Logic (`FirebaseAI.googleAI()`) using the initialized
///    Firebase project (`firebase_options.dart`) with zero embedded keys.
abstract final class GeminiAiClient {
  static const apiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: String.fromEnvironment('GOOGLE_AI_API_KEY'),
  );

  static const chatModel = String.fromEnvironment(
    'HEALTHMATE_CHAT_MODEL',
    defaultValue: 'gemini-3.5-flash-lite',
  );

  static bool get isAvailable => apiKey.isNotEmpty || Firebase.apps.isNotEmpty;

  static Future<String> generateText({
    required String model,
    required String systemPrompt,
    required String userPrompt,
    String? responseMimeType,
    GenerationConfig? firebaseConfig,
    Duration timeout = const Duration(seconds: 35),
    http.Client? httpClient,
  }) async {
    if (apiKey.isNotEmpty) {
      return _restGenerate(
        model: model,
        systemPrompt: systemPrompt,
        parts: [
          {'text': userPrompt},
        ],
        generationConfig: {
          'temperature': firebaseConfig?.temperature ?? 0.3,
          'maxOutputTokens': firebaseConfig?.maxOutputTokens ?? 1600,
          'responseMimeType': ?responseMimeType,
        },
        timeout: timeout,
        httpClient: httpClient,
      );
    }
    final generativeModel = FirebaseAI.googleAI().generativeModel(
      model: model,
      systemInstruction: Content.text(systemPrompt),
      generationConfig:
          firebaseConfig ??
          GenerationConfig(
            temperature: 0.3,
            maxOutputTokens: 1600,
            responseMimeType: responseMimeType,
          ),
      httpClient: httpClient,
    );
    final response = await generativeModel
        .generateContent([Content.text(userPrompt)])
        .timeout(timeout);
    return response.text ?? '';
  }

  static Stream<String> streamText({
    required String model,
    required String systemPrompt,
    required String userPrompt,
    Duration timeout = const Duration(seconds: 40),
  }) async* {
    if (apiKey.isNotEmpty) {
      final full = await _restGenerate(
        model: model,
        systemPrompt: systemPrompt,
        parts: [
          {'text': userPrompt},
        ],
        generationConfig: const {
          'temperature': 0.35,
          'maxOutputTokens': 1800,
        },
        timeout: timeout,
      );
      if (full.isNotEmpty) yield full;
      return;
    }
    final generativeModel = FirebaseAI.googleAI().generativeModel(
      model: model,
      systemInstruction: Content.text(systemPrompt),
      generationConfig: GenerationConfig(
        temperature: 0.35,
        maxOutputTokens: 1800,
      ),
    );
    await for (final chunk in generativeModel
        .generateContentStream([Content.text(userPrompt)])
        .timeout(timeout)) {
      final piece = chunk.text;
      if (piece != null && piece.isNotEmpty) yield piece;
    }
  }

  static Future<String> generateVisionJson({
    required String model,
    required Content systemInstruction,
    required GenerationConfig generationConfig,
    required Uint8List imageBytes,
    required String mimeType,
    required String prompt,
    Duration timeout = const Duration(seconds: 40),
    http.Client? httpClient,
  }) async {
    if (apiKey.isNotEmpty) {
      final sysText = systemInstruction.parts
          .whereType<TextPart>()
          .map((p) => p.text)
          .join('\n');
      return _restGenerate(
        model: model,
        systemPrompt: sysText,
        parts: [
          {
            'inlineData': {
              'mimeType': mimeType,
              'data': base64Encode(imageBytes),
            },
          },
          {'text': prompt},
        ],
        generationConfig: generationConfig.toJson(),
        timeout: timeout,
        httpClient: httpClient,
      );
    }
    final generativeModel = FirebaseAI.googleAI().generativeModel(
      model: model,
      systemInstruction: systemInstruction,
      generationConfig: generationConfig,
      httpClient: httpClient,
    );
    final response = await generativeModel
        .generateContent([
          Content.multi([InlineDataPart(mimeType, imageBytes), TextPart(prompt)]),
        ])
        .timeout(timeout);
    return response.text ?? '';
  }

  static Future<String> _restGenerate({
    required String model,
    required String systemPrompt,
    required List<Map<String, Object?>> parts,
    required Map<String, Object?> generationConfig,
    required Duration timeout,
    http.Client? httpClient,
  }) async {
    final ownClient = httpClient == null;
    final client = httpClient ?? http.Client();
    try {
      final uri = Uri.https(
        'generativelanguage.googleapis.com',
        '/v1beta/models/$model:generateContent',
      );
      final response = await client
          .post(
            uri,
            headers: {
              'content-type': 'application/json',
              'x-goog-api-key': apiKey,
            },
            body: jsonEncode({
              'systemInstruction': {
                'parts': [
                  {'text': systemPrompt},
                ],
              },
              'contents': [
                {'role': 'user', 'parts': parts},
              ],
              'generationConfig': generationConfig,
            }),
          )
          .timeout(timeout);
      if (response.statusCode != 200) {
        throw Exception(
          'HTTP ${response.statusCode}: ${utf8.decode(response.bodyBytes)}',
        );
      }
      final payload =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final candidates = payload['candidates'] as List?;
      if (candidates == null || candidates.isEmpty) return '';
      final content =
          (candidates.first as Map<String, dynamic>)['content']
              as Map<String, dynamic>?;
      final resParts = content?['parts'] as List?;
      if (resParts == null) return '';
      return resParts
          .whereType<Map<String, dynamic>>()
          .where((p) => p['thought'] != true && p['text'] is String)
          .map((p) => p['text'] as String)
          .join();
    } finally {
      if (ownClient) client.close();
    }
  }
}
