import 'dart:convert';
import 'package:flutter/services.dart';

class MerchantResolver {
  MerchantResolver._();

  static Map<String, String> _dict = {};
  static bool _loaded = false;

  // Call once at app startup in main.dart
  static Future<void> load() async {
    if (_loaded) return;
    try {
      final raw = await rootBundle.loadString('assets/merchant_dict.json');
      final data = json.decode(raw) as Map<String, dynamic>;
      _dict = data.map((k, v) => MapEntry(k.toLowerCase(), v.toString()));
      _loaded = true;
    } catch (e) {
      // Silent fail — merchant lookup will return unknown
      _dict = {};
      _loaded = true;
    }
  }

  // Returns merchant name and type from dictionary
  // Returns unknown/single if not found
  static Map<String, String> resolve(String rawText) {
    if (_dict.isEmpty) return {'name': 'unknown', 'type': 'single'};
    final lower = rawText.toLowerCase();
    // Sort by length descending — longer keys match first
    final keys = _dict.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final key in keys) {
      if (lower.contains(key)) {
        return {'name': key, 'type': _dict[key]!};
      }
    }
    return {'name': 'unknown', 'type': 'single'};
  }

  // Returns just the merchant type for a known merchant name
  static String getType(String merchantName) {
    return _dict[merchantName.toLowerCase()] ?? 'single';
  }

  // Exposes raw dictionary for VTT merchant scanning
  static Map<String, String> get dictionary => Map.unmodifiable(_dict);
}
