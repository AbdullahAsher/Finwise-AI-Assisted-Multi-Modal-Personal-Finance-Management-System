import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/budget_service.dart';
import '../services/transaction_service.dart';

class BudgetSetupViewModel extends ChangeNotifier {
  final AuthService authService;

  BudgetSetupViewModel(this.authService);

  double totalIncome = 0.0;
  final Map<String, TextEditingController> controllers = {};
  String? incomeError;
  bool showAdjustmentSuggestion = false;

  final List<Map<String, dynamic>> categories = [
    {"name": "Food", "icon": Icons.restaurant},
    {"name": "Transport", "icon": Icons.directions_bus},
    {"name": "Medicine", "icon": Icons.medical_services},
    {"name": "Groceries", "icon": Icons.shopping_basket},
    {"name": "Rent", "icon": Icons.vpn_key},
    {"name": "Gifts", "icon": Icons.card_giftcard},
    {"name": "Savings", "icon": Icons.savings},
    {"name": "Entertainment", "icon": Icons.confirmation_number},
  ];

  double get totalAllocated {
    double total = 0;
    for (final entry in controllers.entries) {
      total += double.tryParse(entry.value.text) ?? 0;
    }
    return total;
  }

  double get remaining => totalIncome - totalAllocated;

  void initControllers() {
    for (var cat in categories) {
      controllers[cat['name'] as String] = TextEditingController(text: '0');
    }
  }

  void disposeControllers() {
    for (final c in controllers.values) {
      c.dispose();
    }
    controllers.clear();
  }

  Future<void> loadBudget() async {
    final email = authService.currentUser?.email;
    if (email == null || email.isEmpty) return;

    final saved = await BudgetService.instance.loadForUser(email);
    if (saved == null) return;

    totalIncome = saved.monthlyIncome;
    for (final key in saved.allocations.keys) {
      if (controllers.containsKey(key)) {
        controllers[key]!.text = saved.allocations[key]!.toStringAsFixed(0);
      }
    }
    notifyListeners();
  }

  bool validateBudget(String incomeText) {
    final income = double.tryParse(incomeText);
    if (income == null || income <= 0) {
      incomeError = 'Please enter a valid monthly income greater than 0.';
      notifyListeners();
      return false;
    }
    incomeError = null;
    totalIncome = income;
    notifyListeners();
    return true;
  }

  void applySuggestedAdjustments() {
    if (totalIncome <= 0 || totalAllocated <= 0) return;
    final scale = totalIncome / totalAllocated;
    for (final entry in controllers.entries) {
      final current = double.tryParse(entry.value.text) ?? 0;
      entry.value.text = (current * scale).toStringAsFixed(0);
    }
    showAdjustmentSuggestion = false;
    notifyListeners();
  }

  void dismissAdjustmentSuggestion() {
    showAdjustmentSuggestion = false;
    notifyListeners();
  }

  Future<bool> saveBudget() async {
    final email = authService.currentUser?.email;
    if (email == null || email.isEmpty) return false;

    if (remaining < 0) {
      showAdjustmentSuggestion = true;
      notifyListeners();
      return false;
    }

    final allocations = <String, double>{};
    controllers.forEach((key, controller) {
      allocations[key] = double.tryParse(controller.text) ?? 0.0;
    });

    final budget = BudgetData(
      monthlyIncome: totalIncome,
      allocations: allocations,
    );

    final shouldAddIncome = await BudgetService.instance.saveForUser(email, budget);

    if (shouldAddIncome) {
      final entry = TransactionEntry(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: 'Monthly Income',
        category: 'Income',
        amount: totalIncome,
        dateTime: DateTime.now(),
      );
      await TransactionService.instance.addForUser(email, entry);
    }

    return true;
  }
}
