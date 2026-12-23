import 'package:flutter/material.dart';
import '../theme/finwise_theme.dart';
import 'package:google_fonts/google_fonts.dart';
import 'custom_nav_bar.dart';
import 'custom_chatbot_fab.dart';
import 'add_expenses_screen.dart';
import 'edit_expense_screen.dart';
import 'profile_home_screen.dart';
import '../services/auth_service.dart';
import '../services/transaction_service.dart';
import '../services/budget_service.dart';

class CategoryDetailScreen extends StatefulWidget {
  final String categoryName;
  final IconData categoryIcon;

  const CategoryDetailScreen({
    super.key,
    required this.categoryName,
    required this.categoryIcon,
  });

  @override
  State<CategoryDetailScreen> createState() => _CategoryDetailScreenState();
}

class _CategoryDetailScreenState extends State<CategoryDetailScreen> {
  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);
  static const kFormBg = Color(0xFFF3F2FF);
  static const kCategoryIconBg = Color(0xFF81C9CC);
  static const kAccentPurple = Color(0xFF5E5F92);

  final TextEditingController _searchController = TextEditingController();

  List<TransactionEntry> _allTransactions = [];
  List<TransactionEntry> _filteredTransactions = [];
  bool _isLoading = true;
  double _categoryBudget = 0.0;
  double _totalBalance = 0.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadTransactions();
      _loadBudget();
    });
  }

  Future<void> _loadTransactions() async {
    final auth = AuthScope.of(context);
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      setState(() {
        _allTransactions = [];
        _filteredTransactions = [];
        _isLoading = false;
      });
      return;
    }

    final list = await TransactionService.instance.loadForUser(email);
    list.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    final categoryOnly = list.where((entry) => entry.category == widget.categoryName).toList();
    if (!mounted) return;
    
    setState(() {
      _allTransactions = list;
      _filteredTransactions = categoryOnly;
      _isLoading = false;
    });
  }

  Future<void> _loadBudget() async {
    final auth = AuthScope.of(context);
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) return;
    
    final saved = await BudgetService.instance.loadForUser(email);
    if (!mounted) return;
    
    // Calculate total balance from all transactions
    final totalBal = _allTransactions.fold(0.0, (sum, entry) => sum + entry.amount);
    
    setState(() {
      _categoryBudget = saved?.allocations[widget.categoryName] ?? 0.0;
      _totalBalance = totalBal;
    });
  }

  void _runFilter(String enteredKeyword) {
    List<TransactionEntry> results = [];
    if (enteredKeyword.isEmpty) {
      results = _allTransactions.where((entry) => entry.category == widget.categoryName).toList();
    } else {
      results = _allTransactions
          .where((entry) => entry.category == widget.categoryName)
          .where((entry) => entry.title.toLowerCase().contains(enteredKeyword.toLowerCase()))
          .toList();
    }

    setState(() {
      _filteredTransactions = results;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      extendBody: true,
      bottomNavigationBar: const CustomBottomNavBar(selectedIndex: 3),
      floatingActionButton: const CustomChatbotFAB(),
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: FinwiseTheme.gradientColors(context),
              ),
            ),
          ),
          _buildAnimatedBubble(left: -329, top: -446, size: 700),
          _buildAnimatedBubble(left: -225, top: -342, size: 492),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildAppBar(),
                _buildTopStats(),
                const SizedBox(height: 15),
                _buildSearchBar(),
                const SizedBox(height: 25),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: FinwiseTheme.formBg(context),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(60),
                        topRight: Radius.circular(60),
                      ),
                    ),
                    child: _fadeIn(
                      delay: 200,
                      child: AnimatedPadding(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOut,
                        padding: EdgeInsets.fromLTRB(
                          25,
                          40,
                          25,
                          20 + MediaQuery.of(context).viewInsets.bottom,
                        ),
                        child: ListView(
                          physics: const BouncingScrollPhysics(),
                          children: [
                            Text(
                              "Results",
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.bold,
                                color: FinwiseTheme.textPrimary(context),
                              ),
                            ),
                            const SizedBox(height: 15),
                            if (_isLoading)
                              const SizedBox(height: 80)
                            else if (_filteredTransactions.isNotEmpty)
                              ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _filteredTransactions.length,
                                itemBuilder: (context, index) {
                                  return _buildTransactionItem(
                                    _filteredTransactions[index],
                                  );
                                },
                              )
                            else
                              Center(
                                child: Text(
                                  "No transactions to show",
                                  style: GoogleFonts.poppins(color: FinwiseTheme.textSecondary(context)),
                                ),
                              ),
                            const SizedBox(height: 20),
                            Center(
                              child: ElevatedButton(
                                onPressed: () async {
                                  final added = await Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (context) => const AddExpensesScreen()),
                                  );
                                  if (added == true) {
                                    await _loadTransactions();
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF5E5F92),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 40,
                                    vertical: 12,
                                  ),
                                ),
                                child: Text(
                                  "Add Expenses",
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: () => Navigator.maybePop(context),
            child: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          Text(
            widget.categoryName,
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w600,
            ),
          ),
          Row(
            children: [
              const SizedBox(width: 12),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const ProfileHomeScreen()),
                  );
                },
                child: const CircleAvatar(
                  backgroundColor: kAccentPurple,
                  child: Icon(Icons.person_outline, color: Colors.white),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25),
      child: Container(
        height: 55,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.15),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withOpacity(0.3)),
        ),
        child: TextField(
          controller: _searchController,
          onChanged: (value) => _runFilter(value),
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: "Search in ${widget.categoryName}...",
            hintStyle: GoogleFonts.poppins(color: Colors.white70, fontSize: 14),
            prefixIcon: const Icon(Icons.search, color: Colors.white70),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, color: Colors.white70),
                    onPressed: () {
                      _searchController.clear();
                      _runFilter('');
                    },
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 15),
          ),
        ),
      ),
    );
  }

  Widget _buildTopStats() {
    final totalExpense = _totalExpenses;
    // Show category budget if available, otherwise show total balance
    final displayBalance = _categoryBudget > 0 ? _categoryBudget : _totalBalance;
    final usagePercent = displayBalance > 0 ? (totalExpense / displayBalance).clamp(0.0, 1.0) : 0.0;
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 10),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildMiniStat(
                _categoryBudget > 0 ? "Budget" : "Total Balance",
                _formatCurrency(displayBalance, signed: true),
                Icons.outbox,
              ),
              Container(width: 1, height: 40, color: Colors.white30),
              _buildMiniStat(
                "Total Expense",
                _formatCurrency(totalExpense, signed: true),
                Icons.move_to_inbox,
                isExpense: true,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            height: 25,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Stack(
              children: [
                FractionallySizedBox(
                  widthFactor: usagePercent,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      "${(usagePercent * 100).round()}%",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 15,
                  top: 4,
                  child: Text(
                    _formatCurrency(displayBalance),
                    style: GoogleFonts.poppins(
                      color: FinwiseTheme.textPrimary(context),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.check_box_outlined, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  displayBalance > 0
                      ? "${(usagePercent * 100).round()}% of ${_categoryBudget > 0 ? 'budget' : 'balance'} has been used!"
                      : _categoryBudget > 0
                          ? "No budget allocated for this category."
                          : "Set a budget to track spending.",
                  style: GoogleFonts.poppins(color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildMiniStat(String label, String amount, IconData icon, {bool isExpense = false}) {
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, color: Colors.white, size: 16),
            const SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.poppins(color: Colors.white70, fontSize: 12),
            )
          ],
        ),
        Text(
          amount,
          style: GoogleFonts.poppins(
            color: isExpense ? Colors.cyanAccent : Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  double get _totalExpenses {
    return _filteredTransactions
        .where((entry) => entry.amount < 0)
        .fold(0.0, (sum, entry) => sum + entry.amount.abs());
  }

  String _formatCurrency(double amount, {bool signed = false}) {
    final value = amount.abs().toStringAsFixed(2);
    if (signed) {
      final sign = amount < 0 ? '-' : '';
      return '$sign Rs $value';
    }
    return 'Rs $value';
  }

  Widget _buildTransactionItem(TransactionEntry entry) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Dismissible(
        key: Key('${entry.id}'),
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            final confirmed = await _showDeleteDialog(entry.title);
            if (confirmed != true) return false;
            
            final auth = AuthScope.of(context);
            final email = auth.currentUser?.email;
            if (email != null) {
              await TransactionService.instance.deleteForUser(email, entry.id);
              await _loadTransactions();
            }
            return true;
          } else if (direction == DismissDirection.endToStart) {
            final updated = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => EditExpenseScreen(entry: entry),
              ),
            );
            if (updated == true) {
              await _loadTransactions();
            }
            return false;
          }
          return false;
        },
        background: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: Colors.red,
            borderRadius: BorderRadius.circular(15),
          ),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.only(left: 20),
          child: const Icon(Icons.delete, color: Colors.white, size: 28),
        ),
        secondaryBackground: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: Colors.blue,
            borderRadius: BorderRadius.circular(15),
          ),
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          child: const Icon(Icons.edit, color: Colors.white, size: 28),
        ),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: FinwiseTheme.cardOnForm(context),
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: kCategoryIconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(widget.categoryIcon, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: FinwiseTheme.textPrimary(context),
                      ),
                    ),
                    Text(
                      _formatDateTime(entry.dateTime),
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: FinwiseTheme.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                _formatCurrency(entry.amount.abs(), signed: true),
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: entry.amount < 0 ? Colors.red : Colors.green,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDateTime(DateTime dateTime) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${dateTime.day} ${months[dateTime.month - 1]}, ${dateTime.year}';
  }

  Future<bool?> _showDeleteDialog(String title) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          "Delete Transaction?",
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        content: Text("Are you sure you want to delete \"$title\"?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: const StadiumBorder(),
            ),
            child: const Text(
              "Delete",
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fadeIn({required Widget child, int delay = 0}) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutQuart,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(offset: Offset(0, 30 * (1 - value)), child: child),
      ),
      child: child,
    );
  }

  Widget _buildAnimatedBubble({required double left, required double top, required double size}) {
    return Positioned(
      left: left,
      top: top,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 1500),
        curve: Curves.elasticOut,
        builder: (context, value, child) => Transform.scale(scale: value, child: child),
        child: Opacity(
          opacity: 0.50,
          child: Container(
            width: size,
            height: size,
            decoration: const ShapeDecoration(
              gradient: LinearGradient(colors: [Color(0xFF191A4C), Color(0xFF3A3CB2)]),
              shape: OvalBorder(),
            ),
          ),
        ),
      ),
    );
  }
}
