import 'package:flutter/foundation.dart';
import '../services/auth_service.dart';
import '../services/transaction_service.dart';

enum TransactionType { all, income, expense }

class TransactionViewModel extends ChangeNotifier {
  final AuthService authService;

  TransactionViewModel(this.authService);

  List<TransactionEntry> _transactions = [];
  bool _isLoading = true;
  TransactionType selectedType = TransactionType.all;

  List<TransactionEntry> get transactions => _transactions;
  bool get isLoading => _isLoading;

  List<TransactionEntry> get filteredTransactions {
    switch (selectedType) {
      case TransactionType.income:
        return _transactions.where((e) => e.amount >= 0).toList();
      case TransactionType.expense:
        return _transactions.where((e) => e.amount < 0).toList();
      default:
        return _transactions;
    }
  }

  double get totalBalance =>
      _transactions.fold(0.0, (sum, e) => sum + e.amount);
  double get totalIncome =>
      _transactions.where((e) => e.amount >= 0).fold(0.0, (sum, e) => sum + e.amount);
  double get totalExpense =>
      _transactions.where((e) => e.amount < 0).fold(0.0, (sum, e) => sum + e.amount.abs());

  void setSelectedType(TransactionType type) {
    selectedType = type;
    notifyListeners();
  }

  Future<void> loadTransactions() async {
    final email = authService.currentUser?.email;
    if (email == null || email.isEmpty) {
      _transactions = [];
      _isLoading = false;
      notifyListeners();
      return;
    }

    _isLoading = true;
    notifyListeners();

    final list = await TransactionService.instance.loadForUser(email);
    list.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    _transactions = list;
    _isLoading = false;
    notifyListeners();
  }
}
