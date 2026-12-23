import 'dart:convert';

import 'package:http/http.dart' as http;

import '../constants/ai_config.dart';
import 'transaction_service.dart';

class AiCategorySuggestion {
  const AiCategorySuggestion({
    required this.category,
    required this.usedModel,
    this.confidence,
    this.warning,
  });

  final String category;
  final bool usedModel;
  final double? confidence;
  final String? warning;
}

class AiTransactionCategoryService {
  AiTransactionCategoryService._();

  static final AiTransactionCategoryService instance =
      AiTransactionCategoryService._();

  static const Map<String, String> _categoryAliases = {
    'donations': 'Donations',
    'entertainment': 'Entertainment',
    'education': 'Education',
    'food': 'Food',
    'gift': 'Gifts',
    'gifts': 'Gifts',
    'groceries': 'Groceries',
    'medicine': 'Medicine',
    'miscellaneous': 'Other',
    'other': 'Other',
    'rent': 'Rent',
    'savings': 'Savings',
    'self care': 'Self Care',
    'selfcare': 'Self Care',
    'shopping': 'Shopping',
    'transport': 'Transport',
    'utilities': 'Utilities',
  };

  Future<AiCategorySuggestion?> suggestCategory({
    String? merchant,
    String? item,
    String? title,
    String? description,
    String? rawText,
    required double amount,
    required String source,
    String merchType = 'single',
    bool preferMerchantOnly = true,
  }) async {
    final mergedText = _joinText([merchant, item, title, description, rawText]);
    if (mergedText.isEmpty) {
      return null;
    }

    final uri = Uri.tryParse(AIConfig.transactionCategorizerUrl);
    if (uri == null) {
      return null;
    }

    final merchantCandidate = _firstNonEmpty([merchant, title]);
    final itemValue = _firstNonEmpty([item, description, title]);
    final shouldUseFallbackText =
        !preferMerchantOnly || _isWeakMerchant(merchantCandidate);

    final payload = <String, dynamic>{
      'merchant': merchantCandidate ?? 'unknown',
      'item': itemValue ?? 'unknown',
      'amount': amount,
      'source': source,
      'merch_type': merchType,
    };
    if (shouldUseFallbackText) {
      payload['raw_text'] = mergedText;
      if ((description?.trim() ?? '').isNotEmpty) {
        payload['description'] = description!.trim();
      }
    }

    try {
      final response = await http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(
            Duration(milliseconds: AIConfig.transactionCategorizerTimeoutMs),
          );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      final rawCategory = (decoded['category_name'] ?? decoded['category'])
          ?.toString();
      final normalized = normalizeCategory(rawCategory);
      if (normalized == null ||
          !TransactionService.categories.contains(normalized)) {
        return null;
      }

      final confidenceRaw =
          decoded['display_confidence'] ?? decoded['confidence'];

      return AiCategorySuggestion(
        category: normalized,
        usedModel: true,
        confidence: _parseConfidence(confidenceRaw),
        warning: decoded['warning']?.toString(),
      );
    } catch (_) {
      return null;
    }
  }

  String? normalizeCategory(String? rawCategory) {
    if (rawCategory == null) return null;
    final cleaned = rawCategory.trim();
    if (cleaned.isEmpty) return null;
    final alias = _categoryAliases[cleaned.toLowerCase()];
    if (alias != null) {
      return alias;
    }
    if (TransactionService.categories.contains(cleaned)) {
      return cleaned;
    }
    return null;
  }

  double? _parseConfidence(Object? raw) {
    if (raw is num) {
      final value = raw.toDouble();
      return value > 1 ? value / 100.0 : value;
    }
    if (raw is String) {
      return _parseConfidence(double.tryParse(raw));
    }
    return null;
  }

  String _joinText(List<String?> parts) {
    return parts
        .map((part) => part?.trim() ?? '')
        .where((part) => part.isNotEmpty)
        .join(' ')
        .trim();
  }

  String? _firstNonEmpty(List<String?> parts) {
    for (final part in parts) {
      final trimmed = part?.trim();
      if (trimmed != null && trimmed.isNotEmpty) {
        return trimmed;
      }
    }
    return null;
  }

  bool _isWeakMerchant(String? merchant) {
    final value = merchant?.trim() ?? '';
    if (value.isEmpty) {
      return true;
    }
    if (value.length < 3) {
      return true;
    }

    final lower = value.toLowerCase();
    const blocked = {
      'receipt',
      'invoice',
      'total',
      'amount',
      'payment',
      'purchase',
      'expense',
      'voice expense',
      'transaction',
      'transfer',
      'paid',
      'spent',
    };
    if (blocked.contains(lower)) {
      return true;
    }

    final alphaCount = RegExp(r'[a-z]').allMatches(lower).length;
    final digitCount = RegExp(r'\d').allMatches(lower).length;
    if (alphaCount < 2) {
      return true;
    }
    if (digitCount > alphaCount) {
      return true;
    }

    return false;
  }
}
