class VoiceExpenseParseResult {
  final String transcript;
  final double? amount;
  final String? category;
  final String? aiSuggestedCategory;
  final String title;
  final String? note;
  final double confidence;
  final double? suggestionConfidence;
  final bool usedWhisperFallback;
  final bool usedModelSuggestion;

  const VoiceExpenseParseResult({
    required this.transcript,
    required this.amount,
    required this.category,
    required this.aiSuggestedCategory,
    required this.title,
    required this.note,
    required this.confidence,
    required this.suggestionConfidence,
    required this.usedWhisperFallback,
    required this.usedModelSuggestion,
  });

  bool get isValid => amount != null && amount! > 0 && category != null;
}
