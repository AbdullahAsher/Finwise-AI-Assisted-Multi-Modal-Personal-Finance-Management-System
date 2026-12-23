import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

import 'firestore_user_scope.dart';

class SavingsData {
  final String name;
  final String iconName;
  final double goal;
  final String description;

  SavingsData({
    required this.name,
    required this.iconName,
    required this.goal,
    this.description = '',
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'iconName': iconName,
    'goal': goal,
    'description': description,
  };

  factory SavingsData.fromJson(Map<String, dynamic> json) => SavingsData(
    name: json['name'] as String,
    iconName: json['iconName'] as String,
    goal: (json['goal'] as num).toDouble(),
    description: json['description'] as String? ?? '',
  );
}

class SavingsService {
  static final SavingsService _instance = SavingsService._internal();

  factory SavingsService() {
    return _instance;
  }

  SavingsService._internal();

  static SavingsService get instance => _instance;

  Future<List<Map<String, dynamic>>> getAllSavingsCategories(
    String email,
  ) async {
    await _migrateLocalDataIfNeeded(email);
    final snapshot = await _collection(email).orderBy('name').get();
    final custom = snapshot.docs.map((doc) => doc.data()).toList();

    // Default savings categories
    final defaults = [
      {
        'name': 'Travel',
        'icon': 'flight_takeoff_rounded',
        'goal': 0.0,
        'isDefault': true,
      },
      {
        'name': 'New House',
        'icon': 'vpn_key_outlined',
        'goal': 0.0,
        'isDefault': true,
      },
      {
        'name': 'Car',
        'icon': 'directions_car_filled_rounded',
        'goal': 0.0,
        'isDefault': true,
      },
      {
        'name': 'Wedding',
        'icon': 'favorite_border_rounded',
        'goal': 0.0,
        'isDefault': true,
      },
    ];

    // Merge: keep updated defaults + add custom
    for (var defaultCat in defaults) {
      if (!custom.any((c) => c['name'] == defaultCat['name'])) {
        custom.add(defaultCat);
      }
    }

    return custom;
  }

  Future<void> addSavingsCategory(
    String email,
    String name,
    String iconName,
    double goal,
    String description,
  ) async {
    await _migrateLocalDataIfNeeded(email);
    await _collection(email).doc(FirestoreUserScope.docIdForName(name)).set({
      'name': name,
      'icon': iconName,
      'goal': goal,
      'description': description,
      'isDefault': false,
    });
  }

  Future<void> updateSavingsCategory(
    String email,
    String oldName,
    String newName,
    String iconName,
    double goal,
    String description,
  ) async {
    await _migrateLocalDataIfNeeded(email);
    final oldId = FirestoreUserScope.docIdForName(oldName);
    final newId = FirestoreUserScope.docIdForName(newName);
    final existing = await _collection(email).doc(oldId).get();
    final updated = {
      'name': newName,
      'icon': iconName,
      'goal': goal,
      'description': description,
      'isDefault': existing.data()?['isDefault'] ?? false,
    };

    if (oldId != newId) {
      final batch = FirestoreUserScope.firestore.batch();
      batch.delete(_collection(email).doc(oldId));
      batch.set(_collection(email).doc(newId), updated);
      await batch.commit();
    } else {
      await _collection(email).doc(oldId).set(updated);
    }
  }

  Future<void> deleteSavingsCategory(String email, String name) async {
    await _migrateLocalDataIfNeeded(email);
    await _collection(
      email,
    ).doc(FirestoreUserScope.docIdForName(name)).delete();
  }

  Future<bool> savingsCategoryExists(String email, String name) async {
    final categories = await getAllSavingsCategories(email);
    return categories.any((c) => c['name'] == name);
  }

  // Icon mapping - same as CategoryService
  Map<String, int> get iconMap => {
    'auto_awesome': 0xe09e,
    'flight_takeoff_rounded': 0xf1b6,
    'vpn_key_outlined': 0xe0ca,
    'directions_car_filled_rounded': 0xf047,
    'favorite_border_rounded': 0xe087,
    'restaurant_rounded': 0xf04a,
    'local_taxi_rounded': 0xf04b,
    'medical_services_rounded': 0xf04c,
    'shopping_cart_rounded': 0xf04d,
    'apartment_rounded': 0xf04e,
    'card_giftcard_rounded': 0xf04f,
    'savings_rounded': 0xf050,
    'movie_rounded': 0xf051,
    'school_rounded': 0xf052,
    'sports_basketball_rounded': 0xf053,
  };

  CollectionReference<Map<String, dynamic>> _collection(String email) {
    return FirestoreUserScope.userDoc(email).collection('savings_categories');
  }

  Future<void> _migrateLocalDataIfNeeded(String email) async {
    final prefs = await SharedPreferences.getInstance();
    final migrationKey =
        'migration.firestore.savings.${FirestoreUserScope.userIdFor(email)}';
    if (prefs.getBool(migrationKey) ?? false) return;

    final customJson = prefs.getString('savings_categories.$email');
    if (customJson != null && customJson.isNotEmpty) {
      final decoded = jsonDecode(customJson) as List<dynamic>;
      final batch = FirestoreUserScope.firestore.batch();
      for (final item in decoded) {
        final data = Map<String, dynamic>.from(item as Map);
        final name = data['name']?.toString() ?? '';
        if (name.trim().isEmpty) continue;
        batch.set(
          _collection(email).doc(FirestoreUserScope.docIdForName(name)),
          data,
        );
      }
      await batch.commit();
    }
    await prefs.setBool(migrationKey, true);
  }
}
