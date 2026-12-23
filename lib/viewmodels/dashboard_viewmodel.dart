import 'package:flutter/foundation.dart';
import '../services/auth_service.dart';
import '../services/transaction_service.dart';
import '../services/budget_service.dart';

class DashboardViewModel extends ChangeNotifier {
  final AuthService authService;

  DashboardViewModel(this.authService);

  List<TransactionEntry> _transactions = [];
  bool _isLoading = true;
  double _monthlyIncome = 0.0;
  String selectedPeriod = 'Monthly';

  List<TransactionEntry> get transactions => _transactions;
  List<TransactionEntry> get filteredTransactions {
    final now = DateTime.now();
    return _transactions.where((entry) {
      switch (selectedPeriod) {
        case 'Daily':
          return _isSameDay(entry.dateTime, now);
        case 'Weekly':
          return _isInCurrentWeek(entry.dateTime, now);
        case 'Monthly':
          return entry.dateTime.year == now.year && entry.dateTime.month == now.month;
        default:
          return true;
      }
    }).toList();
  }
  bool get isLoading => _isLoading;
  double get monthlyIncome => _monthlyIncome;

  double get totalIncome =>
      _transactions.where((e) => e.amount >= 0).fold(0.0, (sum, e) => sum + e.amount);
  double get totalExpenses =>
      _transactions.where((e) => e.amount < 0).fold(0.0, (sum, e) => sum + e.amount.abs());
  double get balance => _transactions.fold(0.0, (sum, e) => sum + e.amount);
  double get revenueLastWeek {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    return _transactions
        .where((e) => e.amount > 0 && e.dateTime.isAfter(cutoff))
        .fold(0.0, (sum, e) => sum + e.amount);
  }
  double get expensesLastWeek {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    return _transactions
        .where((e) => e.amount < 0 && e.dateTime.isAfter(cutoff))
        .fold(0.0, (sum, e) => sum + e.amount.abs());
  }

  void setSelectedPeriod(String period) {
    selectedPeriod = period;
    notifyListeners();
  }

  Future<void> loadData() async {
    final email = authService.currentUser?.email;
    if (email == null || email.isEmpty) {
      _transactions = [];
      _isLoading = false;
      notifyListeners();
      return;
    }

    _isLoading = true;
    notifyListeners();

    final saved = await BudgetService.instance.loadForUser(email);
    final list = await TransactionService.instance.loadForUser(email);
    list.sort((a, b) => b.dateTime.compareTo(a.dateTime));

    _monthlyIncome = saved?.monthlyIncome ?? 0.0;
    _transactions = list;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> deleteTransaction(TransactionEntry entry) async {
    final email = authService.currentUser?.email;
    if (email == null || email.isEmpty) return;
    await TransactionService.instance.deleteForUser(email, entry.id);
    await loadData();
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool _isInCurrentWeek(DateTime date, DateTime now) {
    // Keep week boundaries stable in local time (Monday..Sunday).
    final startOfWeek = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    final endOfWeek = startOfWeek.add(const Duration(days: 7));
    return !date.isBefore(startOfWeek) && date.isBefore(endOfWeek);
  }
}
