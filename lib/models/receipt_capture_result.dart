/// Returned from [OcrScreen] when the user confirms receipt details.
/// Amount may be pre-filled from on-device ML Kit text recognition.
class ReceiptCaptureResult {
  const ReceiptCaptureResult({
    required this.amount,
    this.title,
    this.notes,
    this.suggestedCategory,
    this.confidence,
    this.rawMultiItems,
  });

  factory ReceiptCaptureResult.fromGeminiSingle(Map<String, dynamic> data) {
    return ReceiptCaptureResult(
      amount: (data['extracted_amount'] as num?)?.toDouble() ?? 0.0,
      title: data['extracted_merchant']?.toString() ?? '',
      suggestedCategory: data['category_name']?.toString() ?? 'Other',
      confidence: data['display_confidence'] != null
          ? (data['display_confidence'] as num).toDouble() / 100.0
          : null,
      rawMultiItems: null,
    );
  }

  factory ReceiptCaptureResult.fromGeminiMulti(Map<String, dynamic> data) {
    return ReceiptCaptureResult(
      amount: (data['extracted_amount'] as num?)?.toDouble() ?? 0.0,
      title: data['extracted_merchant']?.toString() ?? '',
      suggestedCategory: 'Multiple',
      confidence: null,
      rawMultiItems: data['items'] as List<dynamic>?,
    );
  }

  final double amount;
  final String? title;
  final String? notes;

  /// Optional category inferred from OCR text (same names as [TransactionService.categories]).
  final String? suggestedCategory;
  final double? confidence;
  final List<dynamic>? rawMultiItems;
}
