import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firestore_user_scope.dart';

class CategoryData {
  final String name;
  final String iconName;
  final String? description;

  CategoryData({required this.name, required this.iconName, this.description});

  Map<String, dynamic> toJson() {
    return {'name': name, 'iconName': iconName, 'description': description};
  }

  static CategoryData fromJson(Map<String, dynamic> json) {
    return CategoryData(
      name: json['name'] as String,
      iconName: json['iconName'] as String,
      description: json['description'] as String?,
    );
  }
}

class CategoryService {
  CategoryService._();

  static final CategoryService instance = CategoryService._();

  SharedPreferences? _prefs;

  // Default categories that always exist
  static const List<Map<String, dynamic>> defaultCategories = [
    {"name": "Food", "icon": Icons.restaurant, "iconName": "restaurant"},
    {
      "name": "Transport",
      "icon": Icons.directions_bus,
      "iconName": "directions_bus",
    },
    {
      "name": "Medicine",
      "icon": Icons.medical_services,
      "iconName": "medical_services",
    },
    {
      "name": "Groceries",
      "icon": Icons.shopping_basket,
      "iconName": "shopping_basket",
    },
    {
      "name": "Shopping",
      "icon": Icons.shopping_cart,
      "iconName": "shopping_cart",
    },
    {"name": "Rent", "icon": Icons.vpn_key, "iconName": "vpn_key"},
    {"name": "Gifts", "icon": Icons.card_giftcard, "iconName": "card_giftcard"},
    {
      "name": "Donations",
      "icon": Icons.volunteer_activism,
      "iconName": "volunteer_activism",
    },
    {"name": "Savings", "icon": Icons.savings, "iconName": "savings"},
    {
      "name": "Self Care",
      "icon": Icons.self_improvement,
      "iconName": "self_improvement",
    },
    {
      "name": "Entertainment",
      "icon": Icons.confirmation_number,
      "iconName": "confirmation_number",
    },
    {"name": "Other", "icon": Icons.category, "iconName": "category"},
  ];

  // Icon mapping for display
  static final Map<String, IconData> iconMap = {
    'restaurant': Icons.restaurant,
    'directions_bus': Icons.directions_bus,
    'medical_services': Icons.medical_services,
    'shopping_basket': Icons.shopping_basket,
    'vpn_key': Icons.vpn_key,
    'card_giftcard': Icons.card_giftcard,
    'volunteer_activism': Icons.volunteer_activism,
    'savings': Icons.savings,
    'self_improvement': Icons.self_improvement,
    'confirmation_number': Icons.confirmation_number,
    'auto_awesome': Icons.auto_awesome,
    'favorite': Icons.favorite,
    'pets': Icons.pets,
    'shopping_bag': Icons.shopping_bag,
    'shopping_cart': Icons.shopping_cart,
    'fastfood': Icons.fastfood,
    'fitness_center': Icons.fitness_center,
    'movie': Icons.movie,
    'brush': Icons.brush,
    'icecream': Icons.icecream,
    'celebration': Icons.celebration,
    'laptop': Icons.laptop,
    'phone_iphone': Icons.phone_iphone,
    'home': Icons.home,
    'school': Icons.school,
    'work': Icons.work,
    'sports_esports': Icons.sports_esports,
    'library_books': Icons.library_books,
    'flight': Icons.flight,
    'hotel': Icons.hotel,
    'local_cafe': Icons.local_cafe,
    'category': Icons.category,
  };

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  Future<List<CategoryData>> loadCustomCategories(String email) async {
    await _migrateLocalDataIfNeeded(email);
    final snapshot = await _collection(email).orderBy('name').get();
    return snapshot.docs
        .map((doc) => CategoryData.fromJson(doc.data()))
        .toList();
  }

  Future<List<Map<String, dynamic>>> getAllCategories(String email) async {
    final customCategories = await loadCustomCategories(email);
    final allCategories = [...defaultCategories];

    for (var customCat in customCategories) {
      allCategories.add({
        "name": customCat.name,
        "icon": iconMap[customCat.iconName] ?? Icons.category,
        "iconName": customCat.iconName,
        "isCustom": true,
      });
    }

    return allCategories;
  }

  Future<void> addCategory(String email, CategoryData category) async {
    await _migrateLocalDataIfNeeded(email);
    await _collection(email)
        .doc(FirestoreUserScope.docIdForName(category.name))
        .set(category.toJson());
  }

  Future<void> updateCategory(
    String email,
    String oldName,
    CategoryData newCategory,
  ) async {
    await _migrateLocalDataIfNeeded(email);
    final oldId = FirestoreUserScope.docIdForName(oldName);
    final newId = FirestoreUserScope.docIdForName(newCategory.name);
    if (oldId != newId) {
      final batch = FirestoreUserScope.firestore.batch();
      batch.delete(_collection(email).doc(oldId));
      batch.set(_collection(email).doc(newId), newCategory.toJson());
      await batch.commit();
    } else {
      await _collection(email).doc(oldId).set(newCategory.toJson());
    }
  }

  Future<void> deleteCategory(String email, String categoryName) async {
    await _migrateLocalDataIfNeeded(email);
    await _collection(
      email,
    ).doc(FirestoreUserScope.docIdForName(categoryName)).delete();
  }

  Future<bool> categoryExists(String email, String categoryName) async {
    // Check if it's a default category
    if (defaultCategories.any((cat) => cat['name'] == categoryName)) {
      return true;
    }

    // Check custom categories
    final customCategories = await loadCustomCategories(email);
    return customCategories.any((cat) => cat.name == categoryName);
  }

  CollectionReference<Map<String, dynamic>> _collection(String email) {
    return FirestoreUserScope.userDoc(email).collection('categories');
  }

  Future<void> _migrateLocalDataIfNeeded(String email) async {
    await init();
    final migrationKey =
        'migration.firestore.categories.${FirestoreUserScope.userIdFor(email)}';
    if (_prefs?.getBool(migrationKey) ?? false) return;

    final raw = _prefs?.getString(_storageKey(email));
    if (raw != null && raw.isNotEmpty) {
      final List<dynamic> jsonList = jsonDecode(raw);
      final batch = FirestoreUserScope.firestore.batch();
      for (final json in jsonList) {
        final category = CategoryData.fromJson(json as Map<String, dynamic>);
        batch.set(
          _collection(
            email,
          ).doc(FirestoreUserScope.docIdForName(category.name)),
          category.toJson(),
        );
      }
      await batch.commit();
    }
    await _prefs?.setBool(migrationKey, true);
  }

  String _storageKey(String email) => 'custom_categories.$email';

  IconData getIconData(String iconName) {
    return iconMap[iconName] ?? Icons.category;
  }
}
