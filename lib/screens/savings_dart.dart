import 'package:flutter/material.dart';
import '../theme/finwise_theme.dart';
import 'package:google_fonts/google_fonts.dart';
import 'custom_nav_bar.dart';
import 'custom_chatbot_fab.dart';
import 'add_savings_category_screen.dart';
import 'edit_savings_category_screen.dart';
import 'savings_detail_screen.dart';
import 'markets_screen.dart';
import 'profile_home_screen.dart';
import '../services/auth_service.dart';
import '../services/savings_service.dart';
import '../services/transaction_service.dart';

class SavingsScreen extends StatefulWidget {
  const SavingsScreen({super.key});

  @override
  State<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends State<SavingsScreen> {
  static const kCategoryColor = Color(0xFF81C9CC);
  static const kAccentPurple = Color(0xFF5E5F92);

  List<TransactionEntry> _transactions = [];
  List<Map<String, dynamic>> _savingsCategories = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadSavingsCategories();
      _loadTransactions();
    });
  }

  Future<void> _loadSavingsCategories() async {
    final auth = AuthScope.of(context);
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      setState(() {
        _savingsCategories = [];
      });
      return;
    }

    final categories = await SavingsService.instance.getAllSavingsCategories(
      email,
    );
    if (!mounted) return;

    setState(() {
      _savingsCategories = categories;
    });
  }

  Future<void> _loadTransactions() async {
    final auth = AuthScope.of(context);
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      setState(() {
        _transactions = [];
      });
      return;
    }

    final list = await TransactionService.instance.loadForUser(email);
    list.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    if (!mounted) return;

    setState(() {
      _transactions = list;
    });
  }

  // SHOW BOTTOM SHEET FOR EDIT/DELETE
  void _showCategoryOptions(Map<String, dynamic> category) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(30),
        decoration: BoxDecoration(
          color: FinwiseTheme.formBg(context),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(40),
            topRight: Radius.circular(40),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 5,
              decoration: BoxDecoration(
                color: FinwiseTheme.textPrimary(context).withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 25),
            Text(
              "Manage ${category['name']}",
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: FinwiseTheme.textPrimary(context),
              ),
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
                  MaterialPageRoute(
                    builder: (context) =>
                        EditSavingsCategoryScreen(category: category),
                  ),
                ).then((_) {
                  _loadSavingsCategories();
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

  Widget _buildOptionTile({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 15),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: FinwiseTheme.textPrimary(context),
              ),
            ),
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
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 25,
                          vertical: 40,
                        ),
                        child: Column(
                          children: [
                            _buildAdvisorShortcut(),
                            const SizedBox(height: 24),
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 3,
                                    crossAxisSpacing: 20,
                                    mainAxisSpacing: 25,
                                    childAspectRatio: 0.85,
                                  ),
                              itemCount: _savingsCategories.length,
                              itemBuilder: (context, index) =>
                                  _buildCategoryItem(_savingsCategories[index]),
                            ),
                            const SizedBox(height: 30),
                            _buildAddButton(),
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

  Widget _buildCategoryItem(Map<String, dynamic> category) {
    return Column(
      children: [
        Expanded(
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SavingsDetailScreen(
                    categoryName: category['name'],
                    categoryIcon: _getIconForCategory(category['icon']),
                    goal: category['goal'] ?? 0.0,
                  ),
                ),
              ).then((_) {
                _loadSavingsCategories();
                _loadTransactions();
              });
            },
            onLongPress: () {
              _showCategoryOptions(category);
            },
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: kCategoryColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                _getIconForCategory(category['icon']),
                color: Colors.white,
                size: 35,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          category['name'],
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: FinwiseTheme.textPrimary(context),
          ),
        ),
      ],
    );
  }

  IconData _getIconForCategory(String iconName) {
    final iconMap = SavingsService.instance.iconMap;
    final codePoint = iconMap[iconName];
    if (codePoint != null) {
      return IconData(codePoint, fontFamily: 'MaterialIcons');
    }
    return Icons.category;
  }

  void _showDeleteConfirmation(String name) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: FinwiseTheme.cardOnForm(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          "Delete $name?",
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: FinwiseTheme.textPrimary(context),
          ),
        ),
        content: Text(
          "This savings goal will be removed.",
          style: GoogleFonts.poppins(
            color: FinwiseTheme.textPrimary(context).withValues(alpha: 0.85),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.maybePop(context),
            child: Text(
              "Cancel",
              style: GoogleFonts.poppins(
                color: FinwiseTheme.textSecondary(context),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              final auth = AuthScope.of(context);
              final email = auth.currentUser?.email;
              if (email != null) {
                await SavingsService.instance.deleteSavingsCategory(
                  email,
                  name,
                );
                await _loadSavingsCategories();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: const StadiumBorder(),
            ),
            child: const Text("Delete", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildAddButton() {
    return GestureDetector(
      onTap: () =>
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const AddSavingsCategoryScreen(),
            ),
          ).then((_) {
            _loadSavingsCategories();
          }),
      child: Container(
        width: double.infinity,
        height: 65,
        decoration: BoxDecoration(
          color: const Color(0xFF393078),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF5345C1).withValues(alpha: 0.3),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.add_circle_outline, color: Colors.white, size: 24),
            const SizedBox(width: 12),
            Text(
              "Add New Savings Goal",
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdvisorShortcut() {
    final totalSaved = _transactions
        .where(
          (entry) => _savingsCategories.any(
            (category) => category['name'] == entry.category,
          ),
        )
        .fold<double>(0.0, (sum, entry) => sum + entry.amount.abs());

    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const MarketsScreen()),
        );
      },
      child: Ink(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0D0E35), Color(0xFF00C296)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(
                Icons.candlestick_chart_rounded,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Live Markets + Advisor',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Savings linked suggestion for Rs ${totalSaved.toStringAsFixed(2)}',
                    style: GoogleFonts.poppins(
                      color: Colors.white.withOpacity(0.85),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, color: Colors.white),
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
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          Text(
            "Savings",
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
                    MaterialPageRoute(
                      builder: (context) => const ProfileHomeScreen(),
                    ),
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

  Widget _buildTopStats() {
    final totalExpense = _totalExpenses;
    final totalBalance = _balance;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildMiniStat(
            "Total Balance",
            _formatCurrency(totalBalance, signed: true),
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
    );
  }

  double get _totalExpenses => _transactions
      .where((entry) => entry.amount < 0)
      .fold(0.0, (sum, entry) => sum + entry.amount.abs());

  double get _balance =>
      _transactions.fold(0.0, (sum, entry) => sum + entry.amount);

  String _formatCurrency(double amount, {bool signed = false}) {
    final value = amount.abs().toStringAsFixed(2);
    if (signed) {
      final sign = amount < 0 ? '-' : '';
      return '$sign Rs $value';
    }
    return 'Rs $value';
  }

  Widget _buildMiniStat(
    String label,
    String amount,
    IconData icon, {
    bool isExpense = false,
  }) {
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, color: Colors.white, size: 16),
            const SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.poppins(color: Colors.white70, fontSize: 12),
            ),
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

  Widget _fadeIn({required Widget child, int delay = 0}) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutQuart,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 30 * (1 - value)),
          child: child,
        ),
      ),
      child: child,
    );
  }

  Widget _buildAnimatedBubble({
    required double left,
    required double top,
    required double size,
  }) {
    return Positioned(
      left: left,
      top: top,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 1500),
        curve: Curves.elasticOut,
        builder: (context, value, child) =>
            Transform.scale(scale: value, child: child),
        child: Opacity(
          opacity: 0.50,
          child: Container(
            width: size,
            height: size,
            decoration: const ShapeDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF191A4C), Color(0xFF3A3CB2)],
              ),
              shape: OvalBorder(),
            ),
          ),
        ),
      ),
    );
  }
}
