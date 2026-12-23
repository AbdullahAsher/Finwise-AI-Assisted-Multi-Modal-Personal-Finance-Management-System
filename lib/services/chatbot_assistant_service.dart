import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../constants/ai_config.dart';

/// Finwise assistant powered by Gemini API with local fallback.
class ChatbotAssistantService {
  ChatbotAssistantService._();
  static final ChatbotAssistantService instance = ChatbotAssistantService._();

  static bool _isKeyConfigured() {
    final k = AIConfig.geminiApiKey.trim();
    if (k.isEmpty) return false;
    if (k == 'YOUR_GEMINI_API_KEY') return false;
    if (k == 'PASTE_YOUR_GEMINI_API_KEY_HERE') return false;
    return true;
  }

  Future<String> replyToText(
    String raw, {
    List<Map<String, String>> conversationHistory = const [],
  }) async {
    final q = raw.trim();
    if (q.isEmpty) {
      return _fallbackReplyToText(raw);
    }

    if (!_isKeyConfigured()) {
      return 'Add your Gemini API key in lib/constants/ai_config.dart (replace YOUR_GEMINI_API_KEY), then hot restart the app.';
    }

    try {
      final result = await _callGemini(
        parts: [
          {'text': _textPromptWithHistory(q, conversationHistory)},
        ],
      );
      if (result.userMessage != null &&
          (result.text == null || result.text!.isEmpty)) {
        return result.userMessage!;
      }
      final full = await _completeTruncatedReply(result);
      if (full.isNotEmpty) {
        return full;
      }
      if (result.userMessage != null) {
        return result.userMessage!;
      }
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('Gemini error: $e\n$st');
      }
      return 'Could not reach Gemini. Check internet permission and try again. (${e.runtimeType})';
    }

    return _fallbackReplyToText(raw);
  }

  Future<String> replyToImage({
    required List<int> imageBytes,
    String mimeType = 'image/jpeg',
    String? userPrompt,
    List<Map<String, String>> conversationHistory = const [],
  }) async {
    if (!_isKeyConfigured()) {
      return 'Add your Gemini API key in lib/constants/ai_config.dart, then hot restart.';
    }

    try {
      final rawPrompt = (userPrompt == null || userPrompt.trim().isEmpty)
          ? 'Analyze this receipt photo. Extract merchant, date, total amount, and suggest a category for personal finance tracking.'
          : userPrompt.trim();
      final prompt = _textPromptWithHistory(rawPrompt, conversationHistory);
      final result = await _callGemini(
        parts: [
          {'text': prompt},
          {
            // REST JSON uses camelCase for Gemini (snake_case often yields empty candidates).
            'inlineData': {
              'mimeType': mimeType,
              'data': base64Encode(imageBytes),
            },
          },
        ],
      );
      final full = await _completeTruncatedReply(result);
      if (full.isNotEmpty) {
        return full;
      }
      if (result.userMessage != null) {
        return result.userMessage!;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Gemini image error: $e');
      }
      return 'Could not analyze the image with Gemini. (${e.runtimeType})';
    }
    return _fallbackImageReply();
  }

  Future<String> _completeTruncatedReply(_GeminiResult initial) async {
    var full = initial.text?.trim() ?? '';
    var finishReason = initial.finishReason;

    for (
      var i = 0;
      i < AIConfig.geminiMaxContinuations &&
          full.isNotEmpty &&
          finishReason == 'MAX_TOKENS';
      i++
    ) {
      final continuation = await _callGemini(
        parts: [
          {
            'text':
                '${AIConfig.systemPrompt}\n\n'
                'The assistant reply below was cut off because of output limits. '
                'Continue from the very next character or word. Do not repeat the part already shown. '
                'End naturally when the answer is complete.\n\n'
                '---\n$full\n---\n\nContinuation only:',
          },
        ],
      );

      final chunk = continuation.text?.trim();
      if (chunk == null || chunk.isEmpty) {
        break;
      }

      full = _appendContinuation(full, chunk);
      finishReason = continuation.finishReason;
    }

    return full;
  }

  static String _appendContinuation(String full, String continuation) {
    final left = full.trimRight();
    final right = continuation.trimLeft();
    if (left.isEmpty) return right;
    if (right.isEmpty) return left;

    final last = left.substring(left.length - 1);
    final first = right.substring(0, 1);
    final needsSpace =
        RegExp(r'[A-Za-z0-9)]').hasMatch(last) &&
        RegExp(r'[A-Za-z0-9(]').hasMatch(first);

    return '$left${needsSpace ? ' ' : ''}$right';
  }

  Future<_GeminiResult> _callGemini({
    required List<Map<String, dynamic>> parts,
  }) async {
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/${AIConfig.geminiModel}:generateContent?key=${AIConfig.geminiApiKey}',
    );

    // Match working dr_genie-style payload: one content turn with parts only (no role).
    final res = await http
        .post(
          uri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {'parts': parts},
            ],
            'generationConfig': {
              'maxOutputTokens': AIConfig.geminiMaxTokens,
              'temperature': AIConfig.geminiTemperature,
            },
            'safetySettings': [
              {
                'category': 'HARM_CATEGORY_HARASSMENT',
                'threshold': 'BLOCK_MEDIUM_AND_ABOVE',
              },
              {
                'category': 'HARM_CATEGORY_HATE_SPEECH',
                'threshold': 'BLOCK_MEDIUM_AND_ABOVE',
              },
              {
                'category': 'HARM_CATEGORY_SEXUALLY_EXPLICIT',
                'threshold': 'BLOCK_MEDIUM_AND_ABOVE',
              },
              {
                'category': 'HARM_CATEGORY_DANGEROUS_CONTENT',
                'threshold': 'BLOCK_MEDIUM_AND_ABOVE',
              },
            ],
          }),
        )
        .timeout(const Duration(seconds: 60));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      final err = _parseApiError(res.body);
      if (kDebugMode) {
        debugPrint(
          'Gemini HTTP ${res.statusCode}: ${res.body.length > 500 ? res.body.substring(0, 500) : res.body}',
        );
      }
      return _GeminiResult(
        userMessage: err != null
            ? 'Gemini error (${res.statusCode}): $err'
            : 'Gemini request failed with status ${res.statusCode}. Check model name and API key.',
      );
    }

    Map<String, dynamic> decoded;
    try {
      final d = jsonDecode(res.body);
      if (d is! Map<String, dynamic>) {
        return const _GeminiResult(
          userMessage: 'Gemini returned an unexpected response shape.',
        );
      }
      decoded = d;
    } catch (_) {
      return const _GeminiResult(userMessage: 'Gemini returned invalid JSON.');
    }

    final blocked = _blockedReason(decoded);
    if (blocked != null) {
      return _GeminiResult(
        userMessage: 'Gemini blocked this request: $blocked. Try rephrasing.',
      );
    }

    final finishReason = _firstCandidateFinishReason(decoded);
    final text = _concatenateCandidateText(decoded);
    if (text != null && text.isNotEmpty) {
      return _GeminiResult(text: text, finishReason: finishReason);
    }

    if (kDebugMode) {
      debugPrint(
        'Gemini empty text, body: ${res.body.length > 800 ? res.body.substring(0, 800) : res.body}',
      );
    }
    return _GeminiResult(
      userMessage:
          'Gemini returned no text. Try a different model in ai_config.dart (e.g. gemini-2.0-flash) or check API quotas.',
      finishReason: finishReason,
    );
  }

  static String? _firstCandidateFinishReason(Map<String, dynamic> decoded) {
    final candidates = decoded['candidates'];
    if (candidates is! List || candidates.isEmpty) return null;
    final first = candidates.first;
    if (first is! Map<String, dynamic>) return null;
    return first['finishReason']?.toString();
  }

  static String? _parseApiError(String body) {
    try {
      final d = jsonDecode(body);
      if (d is Map<String, dynamic> && d['error'] is Map) {
        final err = d['error'] as Map;
        final msg = err['message'];
        if (msg is String) return msg;
      }
    } catch (_) {}
    return null;
  }

  static String? _blockedReason(Map<String, dynamic> decoded) {
    final pf = decoded['promptFeedback'];
    if (pf is Map<String, dynamic>) {
      final br = pf['blockReason'];
      if (br != null && br.toString().isNotEmpty) {
        return br.toString();
      }
    }
    final candidates = decoded['candidates'];
    if (candidates is List && candidates.isNotEmpty) {
      final first = candidates.first;
      if (first is Map<String, dynamic>) {
        final fr = first['finishReason'];
        if (fr == 'SAFETY' || fr == 'RECITATION' || fr == 'OTHER') {
          return fr.toString();
        }
      }
    }
    return null;
  }

  static String? _concatenateCandidateText(Map<String, dynamic> decoded) {
    final candidates = decoded['candidates'];
    if (candidates is! List || candidates.isEmpty) return null;
    final first = candidates.first;
    if (first is! Map<String, dynamic>) return null;
    final content = first['content'];
    if (content is! Map<String, dynamic>) return null;
    final outParts = content['parts'];
    if (outParts is! List || outParts.isEmpty) return null;
    final buffer = StringBuffer();
    for (final p in outParts) {
      if (p is Map<String, dynamic> && p['text'] is String) {
        buffer.write(p['text'] as String);
      }
    }
    final s = buffer.toString().trim();
    return s.isEmpty ? null : s;
  }

  String _textPromptWithHistory(
    String q,
    List<Map<String, String>> conversationHistory,
  ) {
    final trimmedHistory =
        conversationHistory.length > AIConfig.maxConversationHistory
        ? conversationHistory.sublist(
            conversationHistory.length - AIConfig.maxConversationHistory,
          )
        : conversationHistory;
    final historyText = trimmedHistory
        .map(
          (msg) =>
              '${msg['role'] == 'user' ? 'User' : 'Assistant'}: ${msg['content'] ?? ''}',
        )
        .join('\n');

    return '${AIConfig.systemPrompt}\n\n'
        'Previous conversation:\n$historyText\n\n'
        'User: $q\n'
        'Assistant:';
  }

  String _fallbackReplyToText(String raw) {
    final q = raw.toLowerCase().trim();
    if (q.isEmpty) {
      return 'Ask me about budgets, savings, expenses, or categories—I work fully on your device.';
    }

    if (q.contains('budget') || q.contains('spending')) {
      return 'Track spending against your budget on the Analysis tab. Set monthly income and category limits in Budget Setup so alerts stay meaningful.';
    }
    if (q.contains('save') || q.contains('saving')) {
      return 'Use the Savings category and pick a goal when adding an expense. You can manage goals under Categories → Savings.';
    }
    if (q.contains('food') || q.contains('grocer') || q.contains('dining')) {
      return 'Food spending is easier to review under Categories → Food. Add expenses from the + button or scan a receipt from Add Expense.';
    }
    if (q.contains('category') || q.contains('categor')) {
      return 'Default categories cover most needs. Add custom ones from Categories → Add New Category. The app can suggest a category from your title and notes.';
    }
    if (q.contains('receipt') || q.contains('scan') || q.contains('ocr')) {
      return 'Open Add Expense → Scan Receipt, take or choose a photo. Finwise reads text on your device (ML Kit), suggests the total and category, and you confirm before it fills the form.';
    }
    if (q.contains('invest') || q.contains('stock') || q.contains('return')) {
      return 'Use Insights → Investment for a simple compound-growth estimate. It is educational only, not financial advice.';
    }
    if (q.contains('inflat')) {
      return 'Insights → Inflation lets you estimate how rising prices affect a monthly cost over time using your own assumptions.';
    }
    if (q.contains('hello') || q.contains('hi') || q.contains('hey')) {
      return 'Hi! I am your offline Finwise guide. Try: “How do I set a budget?” or “Help with savings.”';
    }
    if (q.contains('help') || q.contains('how')) {
      return 'I can explain budgets, categories, savings goals, receipt capture, and insights. Ask in your own words—no internet required.';
    }

    return 'I match common money questions on-device. Try asking about budgets, savings, categories, receipts, or the Insights tab. For account issues, use Settings.';
  }

  String _fallbackImageReply() {
    return 'I could not process this image online right now. You can still add the expense manually from Add Expense.';
  }
}

class _GeminiResult {
  final String? text;
  final String? userMessage;

  /// e.g. STOP, MAX_TOKENS, SAFETY (from API).
  final String? finishReason;

  const _GeminiResult({this.text, this.userMessage, this.finishReason});
}
