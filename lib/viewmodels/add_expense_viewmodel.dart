import 'package:flutter/foundation.dart';
import '../services/auth_service.dart';
import '../services/transaction_service.dart';
import '../services/budget_service.dart';
import '../services/category_suggester_service.dart';

class AddExpenseViewModel extends ChangeNotifier {
  final AuthService authService;

  AddExpenseViewModel(this.authService);

  String? suggestedCategory;
  bool _isSaving = false;

  bool get isSaving => _isSaving;

  Future<String?> getCategorySuggestion(String title, String description) async {
    suggestedCategory = CategorySuggesterService.instance.suggestCategory(
      description,
      title,
    );
    notifyListeners();
    return suggestedCategory;
  }

  Future<bool> saveExpense({
    required String title,
    required String category,
    required double amount,
    required DateTime dateTime,
    String? description,
  }) async {
    final email = authService.currentUser?.email;
    if (email == null || email.isEmpty) return false;

    _isSaving = true;
    notifyListeners();

    try {
      final entry = TransactionEntry(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: title,
        category: category,
        amount: -amount.abs(),
        dateTime: dateTime,
        description: description,
      );
      await TransactionService.instance.addForUser(email, entry);

      final budget = await BudgetService.instance.loadForUser(email);
      if (budget != null && budget.allocations.containsKey(category)) {
        final alloc = budget.allocations[category]!;
        final updated = Map<String, double>.from(budget.allocations);
        updated[category] = alloc - amount.abs();
        final newBudget = budget.copyWith(allocations: updated);
        await BudgetService.instance.saveForUser(email, newBudget);
      }

      _isSaving = false;
      notifyListeners();
      return true;
    } catch (_) {
      _isSaving = false;
      notifyListeners();
      return false;
    }
  }
}
