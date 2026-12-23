import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firestore_user_scope.dart';

class TransactionEntry {
  final String id;
  final String title;
  final String category;
  final String? savingsGoal;
  final double amount;
  final DateTime dateTime;
  final String? description;

  TransactionEntry({
    required this.id,
    required this.title,
    required this.category,
    this.savingsGoal,
    required this.amount,
    required this.dateTime,
    this.description,
  });

  TransactionEntry copyWith({
    String? title,
    String? category,
    String? savingsGoal,
    double? amount,
    DateTime? dateTime,
    String? description,
  }) {
    return TransactionEntry(
      id: id,
      title: title ?? this.title,
      category: category ?? this.category,
      savingsGoal: savingsGoal ?? this.savingsGoal,
      amount: amount ?? this.amount,
      dateTime: dateTime ?? this.dateTime,
      description: description ?? this.description,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'category': category,
      'savingsGoal': savingsGoal,
      'amount': amount,
      'dateTime': dateTime.toIso8601String(),
      'description': description,
    };
  }

  static TransactionEntry fromJson(Map<String, dynamic> json) {
    final rawDateTime = json['dateTime'];
    final dateTime = rawDateTime is Timestamp
        ? rawDateTime.toDate()
        : DateTime.parse(rawDateTime as String);
    return TransactionEntry(
      id: json['id'] as String,
      title: json['title'] as String,
      category: json['category'] as String,
      savingsGoal: json['savingsGoal'] as String?,
      amount: (json['amount'] as num).toDouble(),
      dateTime: dateTime,
      description: json['description'] as String?,
    );
  }
}

class TransactionService {
  TransactionService._();

  static final TransactionService instance = TransactionService._();

  static const List<String> categories = [
    'Education',
    'Food',
    'Transport',
    'Medicine',
    'Groceries',
    'Shopping',
    'Rent',
    'Utilities',
    'Gifts',
    'Donations',
    'Savings',
    'Self Care',
    'Entertainment',
    'Other',
  ];

  static const Map<String, String> categoryIconNames = {
    'Education': 'school',
    'Food': 'restaurant',
    'Transport': 'directions_bus',
    'Medicine': 'medical_services',
    'Groceries': 'shopping_bag',
    'Shopping': 'shopping_cart',
    'Rent': 'vpn_key',
    'Utilities': 'lightbulb',
    'Gifts': 'card_giftcard',
    'Donations': 'volunteer_activism',
    'Savings': 'savings',
    'Self Care': 'self_improvement',
    'Entertainment': 'confirmation_number',
    'Other': 'category',
  };

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  Future<List<TransactionEntry>> loadForUser(String email) async {
    await _migrateLocalDataIfNeeded(email);
    final snapshot = await _collection(email).orderBy('dateTime').get();
    return snapshot.docs
        .map((doc) => TransactionEntry.fromJson({'id': doc.id, ...doc.data()}))
        .toList();
  }

  Future<void> addForUser(String email, TransactionEntry entry) async {
    await _migrateLocalDataIfNeeded(email);
    await _collection(email).doc(entry.id).set(_firestoreJson(entry));
  }

  Future<void> updateForUser(String email, TransactionEntry entry) async {
    await _migrateLocalDataIfNeeded(email);
    await _collection(email).doc(entry.id).set(_firestoreJson(entry));
  }

  Future<void> deleteForUser(String email, String id) async {
    await _migrateLocalDataIfNeeded(email);
    await _collection(email).doc(id).delete();
  }

  CollectionReference<Map<String, dynamic>> _collection(String email) {
    return FirestoreUserScope.userDoc(email).collection('transactions');
  }

  Map<String, dynamic> _firestoreJson(TransactionEntry entry) {
    final json = entry.toJson()..remove('id');
    return json;
  }

  Future<void> _migrateLocalDataIfNeeded(String email) async {
    await init();
    final migrationKey =
        'migration.firestore.transactions.${FirestoreUserScope.userIdFor(email)}';
    if (_prefs?.getBool(migrationKey) ?? false) return;

    final raw = _prefs?.getString(_storageKey(email));
    if (raw != null && raw.isNotEmpty) {
      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      final batch = FirestoreUserScope.firestore.batch();
      for (final item in decoded) {
        final entry = TransactionEntry.fromJson(item as Map<String, dynamic>);
        batch.set(_collection(email).doc(entry.id), _firestoreJson(entry));
      }
      await batch.commit();
    }
    await _prefs?.setBool(migrationKey, true);
  }

  String _storageKey(String email) => 'transactions.$email';
}

String formatTransactionAmount(double amount) {
  final sign = amount < 0 ? '-' : '';
  final value = amount.abs().toStringAsFixed(2);
  return '$sign Rs $value';
}

String formatTransactionDateTime(DateTime dateTime) {
  final hours = dateTime.hour.toString().padLeft(2, '0');
  final minutes = dateTime.minute.toString().padLeft(2, '0');
  final month = _monthName(dateTime.month);
  return '$hours:$minutes - $month ${dateTime.day}';
}

String _monthName(int month) {
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return months[month - 1];
}
