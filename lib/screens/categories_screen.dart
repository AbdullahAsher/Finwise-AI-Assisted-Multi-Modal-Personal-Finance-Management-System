import 'package:flutter/material.dart';
import '../theme/finwise_theme.dart';
import 'package:google_fonts/google_fonts.dart';
import 'custom_nav_bar.dart';
import 'custom_chatbot_fab.dart';
import 'food_category_screen.dart';
import 'profile_home_screen.dart';
import 'add_category_screen.dart';
import 'edit_category_screen.dart';
import 'edit_expense_screen.dart';
import 'savings_dart.dart';
import 'category_detail_screen.dart';
import 'dashboard_screen.dart';
import '../services/auth_service.dart';
import '../services/budget_service.dart';
import '../services/transaction_service.dart';
import '../services/category_service.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);
  static const kFormBg = Color(0xFFF3F2FF);
  static const kAccentPurple = Color(0xFF5E5F92);
  static const kCategoryColor = Color(0xFF81C9CC);

  List<TransactionEntry> _transactions = [];
  List<TransactionEntry> _filteredTransactions = [];
  bool _isLoading = true;
  double _monthlyIncome = 0.0;
  List<Map<String, dynamic>> categories = [];
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCategories();
      _loadTransactions();
      _loadBudget();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _runFilter(String enteredKeyword) {
    List<TransactionEntry> results = [];
    if (enteredKeyword.isEmpty) {
      setState(() {
        _isSearching = false;
        _filteredTransactions = [];
      });
    } else {
      results = _transactions
          .where((entry) => entry.title.toLowerCase().contains(enteredKeyword.toLowerCase()) ||
                           entry.category.toLowerCase().contains(enteredKeyword.toLowerCase()))
          .toList();
      setState(() {
        _isSearching = true;
        _filteredTransactions = results;
      });
    }
  }

  Future<void> _loadCategories() async {
    final auth = AuthScope.of(context);
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      setState(() {
        categories = [];
      });
      return;
    }
    
    final allCategories = await CategoryService.instance.getAllCategories(email);
    if (!mounted) return;
    
    setState(() {
      categories = allCategories;
    });
  }

  // SHOW BOTTOM SHEET FOR EDIT/DELETE
  void _showCategoryOptions(Map<String, dynamic> category) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(30),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(40),
            topRight: Radius.circular(40),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50, height: 5,
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10)),
            ),
            const SizedBox(height: 25),
            Text(
              "Manage ${category['name']}",
              style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700, color: FinwiseTheme.textPrimary(context)),
            ),
            const SizedBox(height: 25),
            _buildOptionTile(
              icon: Icons.edit_rounded,
              color: const Color.fromARGB(255, 68, 221, 255),
              label: "Edit Category",
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => EditCategoryScreen(category: category)),
                ).then((_) {
                  _loadCategories();
                });
              },
            ),
            const SizedBox(height: 15),
            _buildOptionTile(
              icon: Icons.delete_outline_rounded,
              color: const Color.fromARGB(255, 239, 140, 140),
              label: "Delete Category",
              onTap: () {
                Navigator.pop(context);
                _showDeleteConfirmation(category['name']);
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildOptionTile({required IconData icon, required Color color, required String label, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 15),
            Text(label, style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600, color: color)),
            const Spacer(),
            Icon(Icons.arrow_forward_ios, size: 14, color: color),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
                      borderRadius: BorderRadius.only(topLeft: Radius.circular(60), topRight: Radius.circular(60)),
                    ),
                    child: _fadeIn(
                      delay: 200,
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 40),
                        child: Column(
                          children: [
                            if (_isSearching) ...[
                              Text(
                                "Search Results",
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  color: FinwiseTheme.textPrimary(context),
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 15),
                              if (_filteredTransactions.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 40),
                                  child: Text(
                                    "No transactions found",
                                    style: GoogleFonts.poppins(color: FinwiseTheme.textSecondary(context)),
                                  ),
                                )
                              else
                                ListView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: _filteredTransactions.length,
                                  itemBuilder: (context, index) {
                                    return _buildTransactionItem(_filteredTransactions[index]);
                                  },
                                ),
                            ] else ...[
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  crossAxisSpacing: 20,
                                  mainAxisSpacing: 25,
                                  childAspectRatio: 0.85,
                                ),
                                itemCount: categories.length,
                                itemBuilder: (context, index) => _buildCategoryItem(categories[index]),
                              ),
                              const SizedBox(height: 30),
                              _buildAddButton(),
                            ],
                            const SizedBox(height: 100),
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

  Future<void> _loadTransactions() async {
    final auth = AuthScope.of(context);
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      setState(() {
        _transactions = [];
        _isLoading = false;
      });
      return;
    }

    final list = await TransactionService.instance.loadForUser(email);
    list.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    if (!mounted) {
      return;
    }
    setState(() {
      _transactions = list;
      _filteredTransactions = [];
      _isLoading = false;
    });
  }

  Future<void> _loadBudget() async {
    final auth = AuthScope.of(context);
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      return;
    }
    final saved = await BudgetService.instance.loadForUser(email);
    if (!mounted) {
      return;
    }
    setState(() {
      _monthlyIncome = saved?.monthlyIncome ?? 0.0;
    });
  }

  Widget _buildCategoryItem(Map<String, dynamic> category) {
    final isSavings = category['name'] == 'Savings';
    final isFood = category['name'] == 'Food';
    final isCustom = category['isCustom'] == true;

    return Column(
      children: [
        Expanded(
          child: InkWell(
            onTap: () {
              if (isSavings) {
                Navigator.push(context, MaterialPageRoute(builder: (context) => const SavingsScreen()));
              } else if (isFood) {
                Navigator.push(context, MaterialPageRoute(builder: (context) => const FoodCategoryScreen())).then((_) {
                  _loadCategories();
                  _loadTransactions();
                });
              } else {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CategoryDetailScreen(
                      categoryName: category['name'],
                      categoryIcon: category['icon'],
                    ),
                  ),
                ).then((_) {
                  _loadCategories();
                  _loadTransactions();
                });
              }
            },
            // LONG PRESS TRIGGER for custom categories only
            onLongPress: () {
              if (isCustom) {
                _showCategoryOptions(category);
              }
            },
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: kCategoryColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))
                ],
              ),
              child: Stack(
                children: [
                  Center(
                    child: Icon(category['icon'], color: Colors.white, size: 35),
                  ),
                  if (isCustom)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _showCategoryOptions(category),
                          borderRadius: BorderRadius.circular(20),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(Icons.more_vert_rounded, color: Colors.white, size: 18),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(category['name'], style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600, color: FinwiseTheme.textPrimary(context))),
      ],
    );
  }

  // UI SUPPORT METHODS

  void _showDeleteConfirmation(String name) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text("Delete $name?", style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        content: const Text("This category will be removed from your list."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              final auth = AuthScope.of(context);
              final email = auth.currentUser?.email;
              if (email != null) {
                await CategoryService.instance.deleteCategory(email, name);
                await _loadCategories();
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, shape: const StadiumBorder()),
            child: const Text("Delete", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildAddButton() {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const AddCategoryScreen()),
      ).then((_) {
        _loadCategories();
      }),
      child: Container(
        width: double.infinity, height: 65,
        decoration: BoxDecoration(
          color: const Color(0xFF393078),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: const Color(0xFF5345C1).withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 8))],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.add_circle_outline, color: Colors.white, size: 24),
            const SizedBox(width: 12),
            Text("Add New Category", style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const DashboardScreen()),
            ),
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          Text("Categories", style: GoogleFonts.poppins(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w600)),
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
            hintText: "Search Transactions...",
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
    // Total Balance always shows overall app balance (unfiltered)
    final totalBalance = _balance;
    // Total Expense uses filtered transactions when searching
    final transactionsToUse = _isSearching ? _filteredTransactions : _transactions;
    final totalExpense = transactionsToUse.where((entry) => entry.amount < 0).fold(0.0, (sum, entry) => sum + entry.amount.abs());
    final usagePercent = _monthlyIncome > 0 ? (totalExpense / _monthlyIncome).clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildMiniStat("Total Balance", _formatCurrency(totalBalance, signed: true), Icons.outbox),
          Container(width: 1, height: 40, color: Colors.white30),
          _buildMiniStat("Total Expense", _formatCurrency(totalExpense, signed: true), Icons.move_to_inbox, isExpense: true),
        ],
      ),
    );
  }

  double get _totalIncome => _transactions.where((entry) => entry.amount >= 0).fold(0.0, (sum, entry) => sum + entry.amount);

  double get _totalExpenses => _transactions.where((entry) => entry.amount < 0).fold(0.0, (sum, entry) => sum + entry.amount.abs());

  double get _balance => _transactions.fold(0.0, (sum, entry) => sum + entry.amount);

  String _formatCurrency(double amount, {bool signed = false}) {
    final value = amount.abs().toStringAsFixed(2);
    if (signed) {
      final sign = amount < 0 ? '-' : '';
      return '$sign Rs $value';
    }
    return 'Rs $value';
  }

  Widget _buildMiniStat(String label, String amount, IconData icon, {bool isExpense = false}) {
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, color: Colors.white, size: 16),
            const SizedBox(width: 5),
            Text(label, style: GoogleFonts.poppins(color: Colors.white70, fontSize: 12)),
          ],
        ),
        Text(amount, style: GoogleFonts.poppins(color: isExpense ? Colors.cyanAccent : Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildTransactionItem(TransactionEntry entry) {
    final categoryIcon = _getIconForCategory(entry.category);
    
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
              _runFilter(_searchController.text);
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
              _runFilter(_searchController.text);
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
                  color: kCategoryColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(categoryIcon, color: Colors.white, size: 26),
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
                      '${entry.category} • ${_formatDateTime(entry.dateTime)}',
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

  IconData _getIconForCategory(String categoryName) {
    final category = categories.firstWhere(
      (cat) => cat['name'] == categoryName,
      orElse: () => {'icon': Icons.category},
    );
    return category['icon'] as IconData;
  }

  String _formatDateTime(DateTime dateTime) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${dateTime.day} ${months[dateTime.month - 1]}, ${dateTime.year}';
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
      left: left, top: top,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 1500),
        curve: Curves.elasticOut,
        builder: (context, value, child) => Transform.scale(scale: value, child: child),
        child: Opacity(
          opacity: 0.50,
          child: Container(
            width: size, height: size,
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