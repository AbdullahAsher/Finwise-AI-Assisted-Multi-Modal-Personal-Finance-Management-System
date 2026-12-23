import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../constants/ai_config.dart';
import '../models/voice_expense_parse_result.dart';
import 'ai_transaction_category_service.dart';
import 'category_suggester_service.dart';
import 'merchant_resolver.dart';

class HybridVoiceExpenseService {
  HybridVoiceExpenseService._();
  static final HybridVoiceExpenseService instance =
      HybridVoiceExpenseService._();

  final SpeechToText _speechToText = SpeechToText();
  static const Set<String> _romanUrduFillers = {
    'maine',
    'mein',
    'se',
    'ko',
    'ke',
    'liye',
    'diye',
    'kiya',
    'aaj',
    'kal',
    'abhi',
    'yahan',
    'wahan',
    'gaya',
    'gayi',
    'paid',
    'spent',
    'bought',
    'purchased',
    'at',
    'for',
    'from',
    'to',
    'the',
    'and',
    'or',
    'rupees',
    'rupay',
    'rupiya',
    'rs',
    'pkr',
    'today',
    'yesterday',
    'just',
    'around',
    'about',
    'khareed',
    'khareeda',
    'kharidi',
    'liya',
    'transferred',
    'sent',
    'diya',
    'bheja',
    'wala',
    'wali',
    'walay',
    'sahib',
    'bhai',
    'ka',
    'ki',
    'par',
    'pe',
    'aur',
    'ya',
    'ek',
    'do',
    'teen',
    'char',
    'paanch',
    'hazaar',
    'laakh',
    'sau',
  };

  /// Hold the mic, release to stop. [sessionEnded] must complete when the user
  /// lifts their finger (or cancels). [wasCancelled] should return true if the
  /// user chose Cancel so parsing is skipped.
  Future<VoiceExpenseParseResult?> captureAndParseExpensePushToTalk({
    required Future<void> sessionEnded,
    required bool Function() wasCancelled,
    void Function(String partialTranscript)? onPartialTranscript,
    Duration safetyCap = const Duration(minutes: 2),
  }) async {
    final local = await _captureWithLocalSpeechUntilReleased(
      sessionEnded: sessionEnded,
      wasCancelled: wasCancelled,
      onPartialTranscript: onPartialTranscript,
      safetyCap: safetyCap,
    );
    if (local == null) return null;

    if (_isHighConfidence(local.parsed)) {
      return local.parsed;
    }

    if (local.audioPath == null || AIConfig.openAiApiKey.isEmpty) {
      return local.parsed;
    }

    final whisperTranscript = await _transcribeWithWhisper(local.audioPath!);
    if (whisperTranscript == null || whisperTranscript.trim().isEmpty) {
      return local.parsed;
    }

    final whisperParsed = await _parseTranscript(
      whisperTranscript,
      usedWhisperFallback: true,
    );
    return whisperParsed;
  }

  Future<_LocalCaptureResult?> _captureWithLocalSpeechUntilReleased({
    required Future<void> sessionEnded,
    required bool Function() wasCancelled,
    void Function(String partialTranscript)? onPartialTranscript,
    required Duration safetyCap,
  }) async {
    final hasSpeech = await _speechToText.initialize();
    if (!hasSpeech) {
      return null;
    }

    // Android: SpeechRecognizer and MediaRecorder both need the microphone.
    // Starting them together prevents STT from getting audio and triggers
    // native errors when stopping a recorder that never acquired the track.
    final useFileRecording = !Platform.isAndroid;

    final recorder = AudioRecorder();
    String? audioPath;
    if (useFileRecording && await recorder.hasPermission()) {
      try {
        final tmp = await getTemporaryDirectory();
        final path =
            '${tmp.path}/finwise_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await recorder.start(
          const RecordConfig(
            encoder: AudioEncoder.aacLc,
            bitRate: 128000,
            sampleRate: 44100,
          ),
          path: path,
        );
        audioPath = path;
      } catch (_) {
        audioPath = null;
      }
    }

    VoiceExpenseParseResult? parsed;
    String latestWords = '';
    try {
      await _speechToText.listen(
        onResult: (result) {
          latestWords = result.recognizedWords.trim();
          if (latestWords.isNotEmpty) {
            onPartialTranscript?.call(latestWords);
          }
        },
        listenOptions: SpeechListenOptions(
          partialResults: true,
          listenMode: ListenMode.dictation,
        ),
      );

      await Future.any([sessionEnded, Future<void>.delayed(safetyCap)]);

      if (_speechToText.isListening) {
        await _speechToText.stop();
      }

      if (wasCancelled()) {
        parsed = null;
      } else {
        final transcript = latestWords.trim();
        if (transcript.isEmpty) {
          parsed = null;
        } else {
          parsed = await _parseTranscript(
            transcript,
            usedWhisperFallback: false,
          );
        }
      }
    } finally {
      if (_speechToText.isListening) {
        await _speechToText.stop();
      }
      try {
        if (await recorder.isRecording()) {
          final stoppedPath = await recorder.stop();
          if (stoppedPath != null && stoppedPath.isNotEmpty) {
            audioPath = stoppedPath;
          }
        }
      } catch (_) {}
      await recorder.dispose();
    }

    if (parsed == null) return null;
    return _LocalCaptureResult(parsed: parsed, audioPath: audioPath);
  }

  bool _isHighConfidence(VoiceExpenseParseResult result) {
    return result.isValid && result.confidence >= 0.72;
  }

  Future<String?> _transcribeWithWhisper(String audioPath) async {
    try {
      final file = File(audioPath);
      if (!await file.exists()) {
        return null;
      }

      final uri = Uri.parse('https://api.openai.com/v1/audio/transcriptions');
      final request = http.MultipartRequest('POST', uri)
        ..headers['Authorization'] = 'Bearer ${AIConfig.openAiApiKey}'
        ..fields['model'] = AIConfig.openAiWhisperModel
        ..fields['language'] = 'en'
        ..files.add(await http.MultipartFile.fromPath('file', file.path));

      final streamed = await request.send();
      final body = await streamed.stream.bytesToString();
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        return null;
      }
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      return (decoded['text'] as String?)?.trim();
    } catch (_) {
      return null;
    }
  }

  Future<VoiceExpenseParseResult> _parseTranscript(
    String transcript, {
    required bool usedWhisperFallback,
  }) async {
    final lower = transcript.toLowerCase();
    final amount = _extractAmount(lower);
    final merchant = _extractMerchantCandidate(transcript);
    final strippedItem = _stripFillers(transcript);
    final merchType = MerchantResolver.getType(merchant ?? 'unknown');
    final aiSuggestion = await AiTransactionCategoryService.instance
        .suggestCategory(
          merchant: merchant ?? 'unknown',
          item: strippedItem.isNotEmpty ? strippedItem : 'unknown',
          amount: amount ?? 0.0,
          source: 'voice',
          merchType: merchType,
        );
    final category =
        aiSuggestion?.category ??
        CategorySuggesterService.instance.suggestCategory(lower, merchant) ??
        'Other';
    final title = _deriveTitle(transcript, merchant ?? category);
    final confidence =
        aiSuggestion?.confidence ??
        _scoreConfidence(transcript: lower, amount: amount, category: category);

    return VoiceExpenseParseResult(
      transcript: transcript,
      amount: amount,
      category: category,
      aiSuggestedCategory: aiSuggestion?.category,
      title: title,
      note: transcript,
      confidence: confidence,
      suggestionConfidence: aiSuggestion?.confidence,
      usedWhisperFallback: usedWhisperFallback,
      usedModelSuggestion: aiSuggestion != null,
    );
  }

  String _stripFillers(String text) {
    return text
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.length > 2 && !_romanUrduFillers.contains(t))
        .join(' ')
        .trim();
  }

  double? _extractAmount(String text) {
    final pattern = RegExp(r'(\d+(?:[.,]\d+)?)\s*(k|thousand|rs|rupees|pkr)?');
    final matches = pattern.allMatches(text);
    for (final m in matches) {
      final raw = (m.group(1) ?? '').replaceAll(',', '');
      final parsed = double.tryParse(raw);
      if (parsed == null) continue;
      final suffix = (m.group(2) ?? '').toLowerCase();
      if (suffix == 'k' || suffix == 'thousand') {
        return parsed * 1000;
      }
      return parsed;
    }
    return null;
  }

  String _deriveTitle(String transcript, String? category) {
    final compactLabel = category?.trim();
    if (compactLabel != null &&
        compactLabel.isNotEmpty &&
        compactLabel.length <= 40) {
      return compactLabel;
    }
    final cleaned = transcript.trim();
    if (cleaned.isEmpty) {
      return category ?? 'Voice Expense';
    }
    final compact = cleaned.length > 40
        ? '${cleaned.substring(0, 40)}...'
        : cleaned;
    return compact;
  }

  String? _extractMerchantCandidate(String transcript) {
    // First try dictionary lookup — most reliable
    final lower = transcript.toLowerCase();
    final dict = MerchantResolver.dictionary;

    if (dict.isNotEmpty) {
      final keys = dict.keys.toList()
        ..sort((a, b) => b.length.compareTo(a.length));
      for (final key in keys) {
        if (lower.contains(key)) {
          return key;
        }
      }
    }

    // Fallback: regex for unknown merchants not in dictionary
    final patterns = <RegExp>[
      RegExp(
        r"\b(?:at|from|on|into)\s+([a-z0-9 &'\.\-]{2,40})",
        caseSensitive: false,
      ),
      RegExp(r"\bfor\s+([a-z0-9 &'\.\-]{2,40})", caseSensitive: false),
    ];
    for (final pattern in patterns) {
      final match = pattern.firstMatch(transcript);
      final candidate = match?.group(1)?.trim();
      if (candidate != null && candidate.isNotEmpty) {
        return candidate;
      }
    }
    return null;
  }

  double _scoreConfidence({
    required String transcript,
    required double? amount,
    required String? category,
  }) {
    double score = 0.2;
    if (amount != null && amount > 0) score += 0.4;
    if (category != null) score += 0.3;
    if (transcript.length >= 6) score += 0.1;
    final uncertainWords = ['maybe', 'around', 'approximately', 'about'];
    if (uncertainWords.any(transcript.contains)) {
      score -= 0.15;
    }
    if (score < 0) return 0;
    if (score > 1) return 1;
    return score;
  }
}

class _LocalCaptureResult {
  final VoiceExpenseParseResult parsed;
  final String? audioPath;

  const _LocalCaptureResult({required this.parsed, required this.audioPath});
}
