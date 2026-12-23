import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import 'category_suggester_service.dart';
import 'merchant_resolver.dart';
import 'transaction_service.dart';

/// On-device receipt text extraction + heuristics for total and merchant (no cloud).
class ReceiptOcrService {
  ReceiptOcrService._();
  static final ReceiptOcrService instance = ReceiptOcrService._();

  static final RegExp _currencyPrefix = RegExp(
    r'(?:rs\.?|pkr|pkrs?|rupees?|usd|us\$|\$)\s*([\d,]+\.?\d*)',
    caseSensitive: false,
  );
  static final RegExp _twoDecimals = RegExp(
    r'(?:^|[^\d,])((?:\d{1,3}(?:,\d{3})+|\d{1,7})\.\d{2})\b',
  );

  /// Totals often appear as `5,772` or `6,063.00` without forcing two decimals.
  static final RegExp _commaGroupedMoney = RegExp(
    r'\b(\d{1,3}(?:,\d{3})+)(?:\.\d{1,2})?\b',
  );
  static final RegExp _looksLikeDate = RegExp(
    r'\b(\d{1,2}[/-]\d{1,2}[/-]\d{2,4}|\d{4}[/-]\d{1,2}[/-]\d{1,2})\b',
  );
  static final RegExp _moneyLike = RegExp(r'[\$]\s*\d|\d+[.,]\d{2}\b');
  static final RegExp _phoneLike = RegExp(
    r'(?:\+?\d{2,4}[\s-]?)?(?:\d{3,4}[\s-]?){2,4}\d{2,4}',
  );
  static final RegExp _taxIdLike = RegExp(
    r'\b(?:ntn|strn|gst|stn|fbr|invoice|receipt|order|terminal|cashier|pos)\b',
    caseSensitive: false,
  );
  static final RegExp _addressLike = RegExp(
    r'\b(?:street|st\.?|road|rd\.?|markaz|sector|phase|block|floor|plaza|mall|city|islamabad|lahore|karachi|rawalpindi)\b',
    caseSensitive: false,
  );

  Future<ReceiptOcrExtraction> extractFromImageFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      return const ReceiptOcrExtraction(fullText: '', lines: []);
    }

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      var pathForMl =
          await _prepareForOcr(filePath, aggressive: false) ?? filePath;

      var recognized = await recognizer.processImage(
        InputImage.fromFilePath(pathForMl),
      );
      var lines = _mergeLineSources(recognized);

      if (_isWeakOcr(lines)) {
        final pathAgg = await _prepareForOcr(filePath, aggressive: true);
        if (pathAgg != null) {
          final r2 = await recognizer.processImage(
            InputImage.fromFilePath(pathAgg),
          );
          final lines2 = _mergeLineSources(r2);
          if (_textQuality(lines2) > _textQuality(lines)) {
            recognized = r2;
            lines = lines2;
          }
        }
      }

      if (lines.isEmpty || _textQuality(lines) < 30) {
        final raw = await recognizer.processImage(
          InputImage.fromFilePath(filePath),
        );
        final linesRaw = _mergeLineSources(raw);
        if (_textQuality(linesRaw) > _textQuality(lines)) {
          recognized = raw;
          lines = linesRaw;
        }
      }

      lines = _sanitizeLines(lines);
      final fullText = lines.join('\n');
      var amount = _pickTotalAmount(lines);
      amount = _repairAmountIfSuspicious(amount, fullText);
      final title = _pickMerchantTitle(lines);
      // Preprocess all OCR lines
      final processedLines = lines
          .map((line) => _preprocessOcrText(line))
          .toList();

      // Extract merchant from dictionary
      final fullProcessedText = processedLines.join(' ');
      final merchantResult = MerchantResolver.resolve(fullProcessedText);
      final merchantName = merchantResult['name']!;

      // Extract amount and item
      if (amount == null || amount == 0) {
        final extractedAmount = _extractAmount(processedLines);
        if (extractedAmount > 0) {
          amount = extractedAmount;
        }
      }
      final item = _extractItem(processedLines, merchantName);
      final cleanText = item != 'unknown'
          ? item
          : _extractCleanText(lines, merchant: title, amount: amount);
      String? category;
      final resolvedMerchantName = merchantName != 'unknown'
          ? merchantName
          : title;
      if (fullProcessedText.isNotEmpty ||
          (resolvedMerchantName != null && resolvedMerchantName.isNotEmpty)) {
        category = CategorySuggesterService.instance.suggestCategory(
          fullProcessedText.toLowerCase(),
          resolvedMerchantName,
        );
        if (category != null &&
            !TransactionService.categories.contains(category)) {
          category = null;
        }
      }
      return ReceiptOcrExtraction(
        fullText: fullText,
        lines: lines,
        suggestedAmount: amount,
        suggestedTitle: title,
        suggestedCategory: category,
        cleanText: cleanText,
      );
    } finally {
      await recognizer.close();
    }
  }

  /// Prefer whichever source has more usable characters (flat text often beats sparse blocks on photos of screens).
  static List<String> _mergeLineSources(RecognizedText recognized) {
    final sorted = _linesInReadingOrder(recognized);
    final flat = recognized.text
        .split(RegExp(r'[\n\r]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final sortedScore = _textQuality(sorted);
    final flatScore = _textQuality(flat);
    if (flatScore > sortedScore + 15) {
      return flat;
    }
    if (sorted.isNotEmpty) {
      return sorted;
    }
    return flat;
  }

  static int _textQuality(List<String> lines) {
    final t = lines.join();
    var q = t.length;
    if (_moneyLike.hasMatch(t)) q += 80;
    if (lines.length >= 6) q += 40;
    return q;
  }

  static bool _isWeakOcr(List<String> lines) {
    final t = lines.join();
    if (t.length < 140) return true;
    if (lines.length < 6) return true;
    if (!_moneyLike.hasMatch(t) && t.length < 400) return true;
    return false;
  }

  static List<String> _sanitizeLines(List<String> lines) {
    return lines.map((s) => s.trim()).where((s) {
      if (s.isEmpty) return false;
      if (s == '"' || s == "''" || s == '""') return false;
      return true;
    }).toList();
  }

  /// Decode, fix orientation, resize for ML Kit, grayscale + contrast (helps phone photos & screen glare).
  /// Heavy CPU work runs in a worker isolate so the UI isolate does not freeze.
  static Future<String?> _prepareForOcr(
    String filePath, {
    required bool aggressive,
  }) async {
    try {
      final raw = await File(filePath).readAsBytes();
      final jpg = kIsWeb
          ? _prepareReceiptImageBytes(raw, aggressive)
          : await Isolate.run(() => _prepareReceiptImageBytes(raw, aggressive));
      if (jpg == null || jpg.isEmpty) return null;
      final dir = await getTemporaryDirectory();
      final out = File(
        '${dir.path}/finwise_receipt_ml_${aggressive ? 'a' : 'n'}_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await out.writeAsBytes(jpg);
      return out.path;
    } catch (_) {
      return null;
    }
  }

  /// ML Kit block order is not always top-to-bottom; sort by line bounding box.
  static List<String> _linesInReadingOrder(RecognizedText recognized) {
    final items = <({String text, Rect box})>[];
    for (final block in recognized.blocks) {
      for (final line in block.lines) {
        final t = line.text.trim();
        if (t.isEmpty) continue;
        items.add((text: t, box: line.boundingBox));
      }
    }
    items.sort((a, b) {
      const yTol = 14.0;
      if ((a.box.top - b.box.top).abs() > yTol) {
        return a.box.top.compareTo(b.box.top);
      }
      return a.box.left.compareTo(b.box.left);
    });
    return items.map((e) => e.text).toList();
  }

  static bool _isQuantityOrItemCountLine(String line) {
    final l = line.toLowerCase();
    if (l.contains('total items') || l.contains('total item')) return true;
    if (l.contains('no. of items') || l.contains('no of items')) return true;
    if (l.contains('# items') || l.contains('no items')) return true;
    if (RegExp(r'\bitems\b').hasMatch(l) && RegExp(r'\bqty\b').hasMatch(l)) {
      return true;
    }
    return false;
  }

  /// Footer / policy lines that are never the store name.
  static bool _isPolicyOrFooterTitle(String t) {
    final l = t.toLowerCase();
    if (l.contains('refundable')) return true;
    if (l.contains('exchange') && (l.contains('day') || l.contains('within'))) {
      return true;
    }
    if (l.contains('non exchangeable') || l.contains('non-exchangeable')) {
      return true;
    }
    if (l.contains('non refundable') || l.contains('non-refundable')) {
      return true;
    }
    if (l.contains('frozen') && l.contains('item')) return true;
    if (l.contains('cosmetic') || l.contains('cosmatic')) return true;
    if (l.contains('toys') && (l.contains('non') || l.contains('exchange'))) {
      return true;
    }
    if (l.contains('showing bill')) return true;
    if (l.contains('return policy') || l.contains('no return')) return true;
    return false;
  }

  static int _lineScore(String line) {
    final l = line.toLowerCase();
    if (l.contains('tax') || l.contains('gst') || l.contains('vat')) return 28;
    if (l.contains('discount')) return 34;
    if (l.contains('change')) return 18;
    if (l.contains('round off') || l.contains('rounding')) return 22;
    if (l.contains('service charge')) return 26;
    if (l.contains('tel') || l.contains('phone') || l.contains('ntn')) return 4;
    if (_isQuantityOrItemCountLine(line)) return 10;
    if (RegExp(r'\bbalance\s+to\s+return\b').hasMatch(l)) return 16;
    if (RegExp(r'\bbalance\b').hasMatch(l) &&
        !l.contains('balance due') &&
        !l.contains('total')) {
      return 18;
    }
    if (l.contains('pos charges') || l.contains('pos charge')) return 8;
    if (l.contains('cash paid') ||
        l.contains('amount paid') ||
        l.contains('tendered') ||
        l.contains('amount tendered')) {
      return 42;
    }
    if (RegExp(r'\bg\.?\s*totals?\b').hasMatch(l)) return 94;
    if (l.contains('grand total')) return 97;
    if (l.contains('receipt total') ||
        l.contains('invoice total') ||
        l.contains('order total')) {
      return 93;
    }
    if (l.contains('amount due') ||
        l.contains('balance due') ||
        l.contains('payable')) {
      return 95;
    }
    if (l.contains('total amount') || l.contains('total:')) return 90;
    if (l.contains('net total') || l.contains('net amount')) return 99;
    if (l.contains('gross total')) return 78;
    if (RegExp(r'\btotals?\b').hasMatch(l) &&
        RegExp(r'\bqty\b').hasMatch(l) &&
        RegExp(r'\bamount\b').hasMatch(l)) {
      return 88;
    }
    if (l.contains('total') &&
        !l.contains('subtotal') &&
        !l.contains('sub-total')) {
      return 85;
    }
    if (l.contains('subtotal') || l.contains('sub-total')) return 35;
    if (_currencyPrefix.hasMatch(l)) return 55;
    return 8;
  }

  static double? _repairAmountIfSuspicious(double? picked, String fullText) {
    if (picked != null && picked >= 100) return picked;
    final fromText = _extractTotalFromFullText(fullText);
    if (fromText == null) return picked;
    if (picked == null || fromText > picked) return fromText;
    return picked;
  }

  /// When line order is scrambled, scan raw OCR for common total labels.
  static double? _extractTotalFromFullText(String text) {
    if (text.trim().isEmpty) return null;
    final patterns = <RegExp>[
      RegExp(
        r'\bnet\s*total\s*[:\-]?\s*([\d]{1,3}(?:,\d{3})+|\d{4,7})(?:\.\d{1,2})?\b',
        caseSensitive: false,
      ),
      RegExp(
        r'\bg\.?\s*totals?\s*[:\-]?\s*([\d]{1,3}(?:,\d{3})+|\d{4,7})(?:\.\d{1,2})?\b',
        caseSensitive: false,
      ),
      RegExp(
        r'\bgrand\s*total\s*[:\-]?\s*([\d]{1,3}(?:,\d{3})+|\d{4,7})(?:\.\d{1,2})?\b',
        caseSensitive: false,
      ),
      RegExp(
        r'\btotals?\s*[:\-][^\n]*?\bamount\s*[:\-]?\s*([\d]{1,3}(?:,\d{3})+|\d{4,7})(?:\.\d{1,2})?\b',
        caseSensitive: false,
      ),
    ];
    for (final re in patterns) {
      double? best;
      for (final m in re.allMatches(text)) {
        final a = _parseAmount(m.group(1)!);
        if (a != null && a >= 50 && a <= 9999999) {
          if (best == null || a > best) best = a;
        }
      }
      if (best != null) return best;
    }
    return null;
  }

  static double? _pickTotalAmount(List<String> lines) {
    double? bestAmount;
    double bestScore = -1;

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      var lineScore = _lineScore(line);
      if (_looksLikePhoneOrTaxCode(line)) continue;
      var amountCandidates = _amountsFromLine(line);
      if (lineScore >= 78) {
        amountCandidates = {
          ...amountCandidates,
          ..._plainMoneyOnTotalLine(line),
        }.toList();
      }

      if (lineScore >= 78 && amountCandidates.isEmpty) {
        for (var j = 1; j <= 2 && i + j < lines.length; j++) {
          final next = lines[i + j].trim();
          final nextAmounts = _amountsFromLine(next);
          if (nextAmounts.length == 1 &&
              next.length < 32 &&
              !_isNoiseLine(next)) {
            amountCandidates = nextAmounts;
            lineScore += 3;
            break;
          }
        }
      }

      for (final a in amountCandidates) {
        if (a < 0.5 || a > 9999999) continue;
        if (_isQuantityOrItemCountLine(line) && a < 500) continue;
        if (lineScore < 40 && a < 100) continue;
        var score = lineScore.toDouble();
        if (_isDefinitelyFinalTotalLine(line)) score += 25;
        if (_isPenaltyAmountLine(line)) score -= 35;
        if (_looksLikeUnitPriceLine(line)) score -= 45;
        if (i >= lines.length - 6) score += 3;
        final combined = score * 10000000 + a;
        if (combined > bestScore) {
          bestScore = combined;
          bestAmount = a;
        }
      }
    }

    if (bestAmount != null) return bestAmount;

    double? fallback;
    for (final line in lines) {
      if (_isQuantityOrItemCountLine(line)) continue;
      if (RegExp(r'\bbalance\b', caseSensitive: false).hasMatch(line) &&
          !line.toLowerCase().contains('balance due')) {
        continue;
      }
      for (final m in _twoDecimals.allMatches(line)) {
        final a = _parseAmount(m.group(1)!);
        if (a == null || a < 50 || a > 9999999) continue;
        if (fallback == null || a > fallback) fallback = a;
      }
    }
    return fallback;
  }

  static bool _isNoiseLine(String line) {
    final l = line.toLowerCase();
    if (l.contains('routing') ||
        l.contains('account') ||
        l.contains('paypal') ||
        l.contains('tel') ||
        l.contains('phone') ||
        l.contains('ntn') ||
        l.contains('strn')) {
      return true;
    }
    return false;
  }

  static bool _isBoilerplateTitle(String t) {
    final l = t.toLowerCase().trim();
    if (l.contains('terms') &&
        (l.contains('&') || l.contains('and') || l.contains('condition'))) {
      return true;
    }
    if (l.contains('payment is due') || l.contains('please make checks')) {
      return true;
    }
    if (l.contains('routing number') || l.contains('bank transfer')) {
      return true;
    }
    if (l.contains('signature') && l.length < 40) return true;
    if (l == 'online receipt' || l.startsWith('receipt #')) return true;
    if (RegExp(r'^[^a-zA-Z]*$').hasMatch(t)) return true;
    return false;
  }

  static List<double> _amountsFromLine(String line) {
    final out = <double>{};
    final l = line.toLowerCase();
    for (final m in _currencyPrefix.allMatches(line)) {
      final a = _parseAmount(m.group(1)!);
      if (a != null) out.add(a);
    }
    for (final m in _commaGroupedMoney.allMatches(line)) {
      final a = _parseAmount(m.group(1)!);
      if (a != null && a >= 1) out.add(a);
    }
    for (final m in _twoDecimals.allMatches(line)) {
      final a = _parseAmount(m.group(1)!);
      if (a != null) out.add(a);
    }
    final labeled = _amountAfterTotalLabel(line);
    if (labeled != null) out.add(labeled);
    for (final m in _summaryAmountAfterKeyword.allMatches(line)) {
      final a = _parseAmount(m.group(1)!);
      if (a == null) continue;
      if (l.contains('total') ||
          (l.contains('qty') && l.contains('amount')) ||
          a >= 500) {
        out.add(a);
      }
    }
    return out.toList();
  }

  static final RegExp _summaryAmountAfterKeyword = RegExp(
    r'\bamount\s*[:\-]\s*([\d]{1,3}(?:,\d{3})+|\d{4,7})(?:\.\d{1,2})?\b',
    caseSensitive: false,
  );

  /// `4931` without commas on `G. Totals: 4931` (high-score lines only).
  static List<double> _plainMoneyOnTotalLine(String line) {
    final l = line.toLowerCase();
    if (!RegExp(r'\btotals?\b').hasMatch(l) &&
        !RegExp(r'\bg\.?\s*totals?\b').hasMatch(l) &&
        !l.contains('net total') &&
        !l.contains('grand total')) {
      return const [];
    }
    final out = <double>{};
    for (final m in RegExp(r'\b(\d{4,6})\b').allMatches(line)) {
      final a = double.tryParse(m.group(1)!);
      if (a != null && a >= 100 && a <= 999999) out.add(a);
    }
    return out.toList();
  }

  /// Picks `5772` from `Net Total: 5,772` when comma/grouping regex misses OCR quirks.
  static final RegExp _totalLabelSuffix = RegExp(
    r'(?:net|grand|gross)\s*total\b|g\.?\s*totals?\b|(?:^|[^\w])totals?\s*:\s*|(?:^|[^\w])total\s*(?:amount|due)\b|(?:^|[^\w])total\s*:\s*|amount\s*due\b|balance\s*due\b|invoice\s*total\b|receipt\s*total\b',
    caseSensitive: false,
  );

  static double? _amountAfterTotalLabel(String line) {
    if (_isQuantityOrItemCountLine(line)) return null;
    if (!_totalLabelSuffix.hasMatch(line)) return null;
    final trailing = RegExp(
      r'(?:^|[^\d])([\d]{1,3}(?:,\d{3})+|\d{4,7})(?:\.\d{1,2})?\s*$',
    );
    final m = trailing.firstMatch(line.trim());
    if (m == null) return null;
    return _parseAmount(m.group(1)!);
  }

  static double? _parseAmount(String raw) {
    final cleaned = raw.replaceAll(',', '').trim();
    return double.tryParse(cleaned);
  }

  static String? _pickMerchantTitle(List<String> lines) {
    String? best;
    var bestScore = -999;
    final headerLimit = math.min(lines.length, 5);
    for (var i = 0; i < headerLimit; i++) {
      final line = lines[i];
      final t = line.trim();
      if (t.length < 4 || t.length > 64) continue;
      if (_looksLikeDate.hasMatch(t)) continue;
      if (RegExp(r'^\d+[\s\d,.-]*$').hasMatch(t)) continue;
      if (RegExp(r'\d').hasMatch(t)) continue;
      if (_isBoilerplateTitle(t)) continue;
      if (_isPolicyOrFooterTitle(t)) continue;
      if (_looksLikePhoneOrTaxCode(t)) continue;
      if (_looksLikeAddressLine(t)) continue;
      final lower = t.toLowerCase();
      if (lower == 'thank you' ||
          lower == 'thanks' ||
          lower.startsWith('www.')) {
        continue;
      }
      if (lower.contains('online receipt') ||
          lower == 'receipt' ||
          lower == 'invoice') {
        continue;
      }
      if (_lineScore(t) >= 80) continue;
      final score = _merchantLineScore(t, index: i);
      if (score > bestScore) {
        bestScore = score;
        best = t;
      }
    }
    return best;
  }

  static String _extractCleanText(
    List<String> lines, {
    required String? merchant,
    required double? amount,
  }) {
    final items = <String>[];
    for (final line in lines) {
      final cleaned = _cleanItemLine(
        line,
        merchant: merchant,
        totalAmount: amount,
      );
      if (cleaned == null || cleaned.isEmpty) continue;
      items.add(cleaned);
    }
    return items.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String? _cleanItemLine(
    String line, {
    required String? merchant,
    required double? totalAmount,
  }) {
    final trimmed = line.trim();
    final lower = trimmed.toLowerCase();
    if (trimmed.isEmpty) return null;
    if (merchant != null && trimmed.toLowerCase() == merchant.toLowerCase()) {
      return null;
    }
    if (_looksLikePhoneOrTaxCode(trimmed) || _looksLikeAddressLine(trimmed)) {
      return null;
    }
    if (_isPenaltyAmountLine(trimmed) || _isDefinitelyFinalTotalLine(trimmed)) {
      return null;
    }
    if (_isBoilerplateTitle(trimmed) || _isPolicyOrFooterTitle(trimmed)) {
      return null;
    }
    if (lower.contains('thank you') ||
        lower.contains('visit again') ||
        lower.contains('cashier') ||
        lower.contains('served by')) {
      return null;
    }

    var candidate = trimmed;
    candidate = candidate.replaceAll(
      RegExp(
        r'\b(?:rs\.?|pkr|rupees?)\s*[-+]?\d[\d,]*(?:\.\d{1,2})?\b',
        caseSensitive: false,
      ),
      ' ',
    );
    candidate = candidate.replaceAll(
      RegExp(r'[-+]?\d[\d,]*(?:\.\d{1,2})?\s*$'),
      ' ',
    );
    candidate = candidate.replaceAll(
      RegExp(r'\bx\s*\d+\b|\bqty\.?\s*\d+\b', caseSensitive: false),
      ' ',
    );
    candidate = candidate.replaceAll(RegExp(r'\b\d+(?:\.\d+)?\b'), ' ');
    candidate = candidate.replaceAll(RegExp(r'[^A-Za-z&/+\-\s]'), ' ');
    candidate = candidate.replaceAll(RegExp(r'\s+'), ' ').trim();

    if (candidate.length < 3) return null;
    if (RegExp(r'^[A-Za-z]{1,2}$').hasMatch(candidate)) return null;
    if (_looksTooGenericForItem(candidate)) return null;
    return candidate;
  }

  static bool _looksTooGenericForItem(String text) {
    final lower = text.toLowerCase();
    const blocked = {
      'subtotal',
      'total',
      'discount',
      'tax',
      'gst',
      'amount due',
      'cash',
      'change',
      'balance',
      'invoice',
      'receipt',
    };
    return blocked.contains(lower);
  }

  static int _merchantLineScore(String line, {required int index}) {
    final lower = line.toLowerCase();
    var score = 0;
    score += math.max(0, 40 - (index * 6));
    final alphaCount = RegExp(r'[A-Za-z]').allMatches(line).length;
    final upperCount = RegExp(r'[A-Z]').allMatches(line).length;
    final digitCount = RegExp(r'\d').allMatches(line).length;
    if (alphaCount >= 4) score += 20;
    if (upperCount >= alphaCount * 0.6) score += 18;
    if (digitCount == 0) score += 10;
    if (digitCount > 0) score -= 80;
    if (lower.contains('&') ||
        lower.contains('mart') ||
        lower.contains('store')) {
      score += 6;
    }
    if (lower.contains('pakistan') ||
        lower.contains('restaurant') ||
        lower.contains('cafe')) {
      score += 8;
    }
    if (_addressLike.hasMatch(lower)) score -= 30;
    if (_taxIdLike.hasMatch(lower)) score -= 35;
    if (_moneyLike.hasMatch(lower)) score -= 45;
    return score;
  }

  static bool _looksLikePhoneOrTaxCode(String line) {
    final lower = line.toLowerCase();
    if (_taxIdLike.hasMatch(lower)) return true;
    if (lower.contains('tel') ||
        lower.contains('phone') ||
        lower.contains('mob')) {
      return true;
    }
    if (_phoneLike.hasMatch(line) &&
        RegExp(r'[A-Za-z]').allMatches(line).length < 4) {
      return true;
    }
    return false;
  }

  static bool _looksLikeAddressLine(String line) {
    final lower = line.toLowerCase();
    if (_addressLike.hasMatch(lower)) return true;
    if (RegExp(r'\b\d+\s+[A-Za-z]').hasMatch(line) && lower.contains(',')) {
      return true;
    }
    return false;
  }

  static bool _isDefinitelyFinalTotalLine(String line) {
    final lower = line.toLowerCase();
    return lower.contains('grand total') ||
        lower.contains('net total') ||
        lower.contains('amount due') ||
        lower.contains('balance due') ||
        lower.contains('final total') ||
        RegExp(r'(^|[^\w])total($|[^\w])').hasMatch(lower) &&
            !lower.contains('subtotal') &&
            !lower.contains('sub total') &&
            !lower.contains('tax');
  }

  static bool _isPenaltyAmountLine(String line) {
    final lower = line.toLowerCase();
    return lower.contains('subtotal') ||
        lower.contains('sub total') ||
        lower.contains('discount') ||
        lower.contains('tax') ||
        lower.contains('gst') ||
        lower.contains('vat') ||
        lower.contains('service charge') ||
        lower.contains('change') ||
        lower.contains('round off') ||
        lower.contains('cash paid');
  }

  static bool _looksLikeUnitPriceLine(String line) {
    final lower = line.toLowerCase();
    if (RegExp(r'\bx\s*\d+\b').hasMatch(lower)) return true;
    if (RegExp(r'\bqty\b').hasMatch(lower)) return true;
    final amounts = _amountsFromLine(line);
    return amounts.length >= 2;
  }

  String _preprocessOcrText(String raw) {
    String t = raw;

    // Slash separators → spaces
    // "KFC/Zinger/Drive-Through" → "KFC Zinger Drive-Through"
    t = t.replaceAll('/', ' ');

    // 2+ consecutive dots → space
    // "Item.....Price" → "Item Price"
    t = t.replaceAll(RegExp(r'\.{2,}'), ' ');

    // Remove commas between digits only
    // "1,200.00" → "1200.00"
    t = t.replaceAllMapped(RegExp(r'(\d),(\d)'), (m) => '${m[1]}${m[2]}');

    // CamelCase → spaced words
    // "ZingerBurger" → "Zinger Burger"
    t = t.replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}');

    // Remove Urdu and Arabic-Indic numerals
    // ۰۱۲۳۴۵۶۷۸۹ and ٠١٢٣٤٥٦٧٨٩
    t = t.replaceAll(RegExp(r'[\u0660-\u0669\u06F0-\u06F9]'), '');

    // Normalize multiple spaces
    t = t.replaceAll(RegExp(r'\s{2,}'), ' ').trim();

    return t;
  }

  double _extractAmount(List<String> lines) {
    final totalKeywords = RegExp(
      r'(?:grand\s*total|net\s*total|total\s*amount|'
      r'amount\s*due|net\s*payable|total\s*payable|'
      r'payable|total|net)',
      caseSensitive: false,
    );
    final amountPattern = RegExp(
      r'(?:rs\.?|pkr\.?)?\s*([\d,]+\.?\d*)',
      caseSensitive: false,
    );

    // Pass 1: find line with total keyword
    // take the LARGEST number on that line
    // iterate reversed so grand total at bottom is found first
    double bestTotal = 0;
    for (final line in lines.reversed) {
      if (totalKeywords.hasMatch(line)) {
        double lineMax = 0;
        for (final m in amountPattern.allMatches(line)) {
          final val = double.tryParse(m.group(1)!.replaceAll(',', '')) ?? 0;
          if (val > lineMax) lineMax = val;
        }
        if (lineMax > bestTotal) bestTotal = lineMax;
      }
    }
    if (bestTotal > 0) return bestTotal;

    // Pass 2: return largest number anywhere on receipt
    // ignores unrealistic values above 10 million
    double largest = 0;
    for (final line in lines) {
      for (final m in amountPattern.allMatches(line)) {
        final val = double.tryParse(m.group(1)!.replaceAll(',', '')) ?? 0;
        if (val > largest && val < 10000000) largest = val;
      }
    }
    return largest;
  }

  String _extractItem(List<String> lines, String merchantName) {
    final candidates = _extractItemCandidates(lines, merchantName);

    // Sort by length descending — longer = more descriptive
    candidates.sort((a, b) => b.length.compareTo(a.length));

    if (candidates.isEmpty) return 'unknown';
    return candidates.take(2).join(', ');
  }

  List<String> _extractItemCandidates(List<String> lines, String merchantName) {
    final noisePatterns = [
      RegExp(r'^\s*$'),
      RegExp(
        r'\b(?:ref|txn|receipt|invoice|bill)\s*#?\d+',
        caseSensitive: false,
      ),
      RegExp(
        r'\b(?:date|time|cashier|counter|terminal)\b',
        caseSensitive: false,
      ),
      RegExp(r'\b(?:tax|vat|gst|discount|change)\b', caseSensitive: false),
      RegExp(r'\b(?:thank you|please come|visit us)\b', caseSensitive: false),
      RegExp(r'^\d{1,2}[\/\-]\d{1,2}[\/\-]\d{2,4}$'),
      RegExp(r'^[*\-=_]{3,}$'),
      RegExp(
        r'\b(?:total|subtotal|grand total|net amount)\b',
        caseSensitive: false,
      ),
    ];

    final pricePattern = RegExp(
      r'(?:rs\.?|pkr\.?)?\s*[\d]+\.?\d*',
      caseSensitive: false,
    );

    final candidates = <String>[];

    for (final line in lines) {
      final lower = line.toLowerCase().trim();

      // Skip if line contains merchant name
      if (lower.contains(merchantName.toLowerCase())) continue;

      // Skip noise lines
      if (noisePatterns.any((p) => p.hasMatch(lower))) continue;

      // Remove prices from line
      var cleaned = line
          .replaceAll(pricePattern, '')
          .replaceAll(RegExp(r'[^\w\s]'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      if (cleaned.length < 3) continue;
      candidates.add(cleaned.toLowerCase());
    }

    return candidates;
  }
}

/// Top-level for [Isolate.run] (decode/resize/encode must not run on the UI isolate).
Uint8List? _prepareReceiptImageBytes(Uint8List raw, bool aggressive) {
  try {
    var image = img.decodeImage(raw);
    if (image == null) return null;
    image = img.bakeOrientation(image);

    final maxSide = math.max(image.width, image.height);
    final minTarget = aggressive ? 2000 : 1700;
    const capSide = 3800;

    if (maxSide < minTarget) {
      final scale = minTarget / maxSide;
      final w = math.max(1, (image.width * scale).round());
      final h = math.max(1, (image.height * scale).round());
      image = img.copyResize(
        image,
        width: w,
        height: h,
        interpolation: img.Interpolation.cubic,
      );
    } else if (maxSide > capSide) {
      final scale = capSide / maxSide;
      final w = math.max(1, (image.width * scale).round());
      final h = math.max(1, (image.height * scale).round());
      image = img.copyResize(
        image,
        width: w,
        height: h,
        interpolation: img.Interpolation.cubic,
      );
    }

    if (aggressive && math.max(image.width, image.height) < 2200) {
      final s = 2400.0 / math.max(image.width, image.height);
      final w = math.max(1, (image.width * s).round());
      final h = math.max(1, (image.height * s).round());
      image = img.copyResize(
        image,
        width: w,
        height: h,
        interpolation: img.Interpolation.cubic,
      );
    }

    image = img.grayscale(image);
    final contrast = aggressive ? 1.38 : 1.18;
    final brightness = aggressive ? 1.09 : 1.04;
    image = img.adjustColor(image, contrast: contrast, brightness: brightness);

    return Uint8List.fromList(
      img.encodeJpg(image, quality: aggressive ? 98 : 96),
    );
  } catch (_) {
    return null;
  }
}

class ReceiptOcrExtraction {
  const ReceiptOcrExtraction({
    required this.fullText,
    required this.lines,
    this.suggestedAmount,
    this.suggestedTitle,
    this.suggestedCategory,
    this.cleanText = '',
    this.backendResult,
    this.rawMultiItems,
  });

  final String fullText;
  final List<String> lines;
  final double? suggestedAmount;
  final String? suggestedTitle;
  final String? suggestedCategory;
  final String cleanText;
  final Map<String, dynamic>? backendResult;
  final List<dynamic>? rawMultiItems;

  bool get hasText => fullText.trim().isNotEmpty;
}
