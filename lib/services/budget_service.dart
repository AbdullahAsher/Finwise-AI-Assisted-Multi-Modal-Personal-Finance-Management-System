import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/ai_config.dart';
import 'firestore_user_scope.dart';

class BudgetData {
  final double monthlyIncome;
  final Map<String, double> allocations;
  final String? lastIncomeMonth;
  final String? periodKey;

  BudgetData({
    required this.monthlyIncome,
    required this.allocations,
    this.lastIncomeMonth,
    this.periodKey,
  });

  BudgetData copyWith({
    double? monthlyIncome,
    Map<String, double>? allocations,
    String? lastIncomeMonth,
    String? periodKey,
  }) {
    return BudgetData(
      monthlyIncome: monthlyIncome ?? this.monthlyIncome,
      allocations: allocations ?? this.allocations,
      lastIncomeMonth: lastIncomeMonth ?? this.lastIncomeMonth,
      periodKey: periodKey ?? this.periodKey,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'monthlyIncome': monthlyIncome,
      'allocations': allocations,
      'lastIncomeMonth': lastIncomeMonth,
      'periodKey': periodKey,
    };
  }

  static BudgetData fromJson(Map<String, dynamic> json) {
    final rawAllocations = json['allocations'] as Map<String, dynamic>? ?? {};
    final allocations = rawAllocations.map(
      (key, value) => MapEntry(key, (value as num).toDouble()),
    );
    return BudgetData(
      monthlyIncome: (json['monthlyIncome'] as num?)?.toDouble() ?? 0.0,
      allocations: allocations,
      lastIncomeMonth: json['lastIncomeMonth'] as String?,
      periodKey: json['periodKey'] as String?,
    );
  }
}

class BudgetService {
  BudgetService._();

  static final BudgetService instance = BudgetService._();

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  Future<BudgetData?> loadForUser(String email) async {
    await _migrateLocalDataIfNeeded(email);
    final snapshot = await _collection(email).doc('current').get();
    final data = snapshot.data();
    if (data == null) return null;
    return BudgetData.fromJson(data);
  }

  Future<bool> saveForUser(String email, BudgetData budget) async {
    await _migrateLocalDataIfNeeded(email);
    final monthKey = _currentMonthKey();
    final normalized = budget.copyWith(periodKey: budget.periodKey ?? monthKey);
    final shouldAddIncome =
        normalized.monthlyIncome > 0 && normalized.lastIncomeMonth != monthKey;
    final updated = shouldAddIncome
        ? normalized.copyWith(lastIncomeMonth: monthKey)
        : normalized;

    await _saveRemoteBudget(email: email, budget: updated);
    await _collection(email).doc('current').set(updated.toJson());
    return shouldAddIncome;
  }

  Future<void> _saveRemoteBudget({
    required String email,
    required BudgetData budget,
  }) async {
    final baseUrl = AIConfig.budgetApiUrl.trim();
    if (baseUrl.isEmpty) return;

    final uri = Uri.parse(baseUrl);
    final payload = <String, dynamic>{
      'email': email,
      'period': budget.periodKey ?? _currentMonthKey(),
      'period_key': budget.periodKey ?? _currentMonthKey(),
      'monthlyIncome': budget.monthlyIncome,
      'monthly_income': budget.monthlyIncome,
      'allocations': budget.allocations,
      'lastIncomeMonth': budget.lastIncomeMonth,
      'last_income_month': budget.lastIncomeMonth,
    };

    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    try {
      final patchResponse = await http
          .patch(uri, headers: headers, body: jsonEncode(payload))
          .timeout(Duration(milliseconds: AIConfig.budgetApiTimeoutMs));
      if (patchResponse.statusCode >= 200 && patchResponse.statusCode < 300) {
        return;
      }

      final postResponse = await http
          .post(uri, headers: headers, body: jsonEncode(payload))
          .timeout(Duration(milliseconds: AIConfig.budgetApiTimeoutMs));
      if (postResponse.statusCode >= 200 && postResponse.statusCode < 300) {
        return;
      }
    } catch (_) {
      // Fall back to local persistence when offline or endpoint is unavailable.
    }
  }

  String _storageKey(String email) => 'budget.$email';

  CollectionReference<Map<String, dynamic>> _collection(String email) {
    return FirestoreUserScope.userDoc(email).collection('budgets');
  }

  Future<void> _migrateLocalDataIfNeeded(String email) async {
    await init();
    final migrationKey =
        'migration.firestore.budget.${FirestoreUserScope.userIdFor(email)}';
    if (_prefs?.getBool(migrationKey) ?? false) return;

    final raw = _prefs?.getString(_storageKey(email));
    if (raw != null && raw.isNotEmpty) {
      final budget = BudgetData.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      await _collection(email).doc('current').set(budget.toJson());
    }
    await _prefs?.setBool(migrationKey, true);
  }

  String _currentMonthKey() {
    final now = DateTime.now();
    final month = now.month.toString().padLeft(2, '0');
    return '${now.year}-$month';
  }
}
