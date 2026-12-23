import 'package:flutter/material.dart';
import '../theme/finwise_theme.dart';
import 'package:google_fonts/google_fonts.dart';
import 'custom_nav_bar.dart';
import 'custom_chatbot_fab.dart';
import 'add_expenses_screen.dart';
import 'edit_expense_screen.dart';
import 'edit_savings_category_screen.dart';
import 'profile_home_screen.dart';
import '../services/auth_service.dart';
import '../services/transaction_service.dart';
import '../services/savings_service.dart';

class SavingsDetailScreen extends StatefulWidget {
  final String categoryName;
  final IconData categoryIcon;
  final double goal;

  const SavingsDetailScreen({
    super.key,
    required this.categoryName,
    required this.categoryIcon,
    required this.goal,
  });

  @override
  State<SavingsDetailScreen> createState() => _SavingsDetailScreenState();
}

class _SavingsDetailScreenState extends State<SavingsDetailScreen> {
  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);
  static const kFormBg = Color(0xFFF3F2FF);
  static const kCategoryColor = Color(0xFF81C9CC);
  static const kAccentPurple = Color(0xFF5E5F92);

  List<TransactionEntry> _allTransactions = [];
  List<TransactionEntry> _savingsTransactions = [];
  bool _isLoading = true;
  double _amountSaved = 0.0;
  double _currentGoal = 0.0;

  @override
  void initState() {
    super.initState();
    _currentGoal = widget.goal;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadTransactions();
    });
  }

  Future<void> _loadTransactions() async {
    final auth = AuthScope.of(context);
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      setState(() {
        _allTransactions = [];
        _savingsTransactions = [];
        _isLoading = false;
      });
      return;
    }

    final list = await TransactionService.instance.loadForUser(email);
    list.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    
    final savingsOnly = list.where((entry) => entry.category == widget.categoryName).toList();
    
    // Calculate amount saved (sum of absolute values, since savings are stored as negative)
    final amountSaved = savingsOnly
        .fold<double>(0.0, (sum, entry) => sum + entry.amount.abs());

    if (!mounted) return;
    
    setState(() {
      _allTransactions = list;
      _savingsTransactions = savingsOnly;
      _amountSaved = amountSaved;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final progressPercent = _currentGoal > 0 ? (_amountSaved / _currentGoal).clamp(0.0, 1.0) : 0.0;
    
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
                const SizedBox(height: 20),
                _buildGoalCard(progressPercent),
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
                              "Transactions",
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.bold,
                                color: FinwiseTheme.textPrimary(context),
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 15),
                            if (_isLoading)
                              const SizedBox(height: 80)
                            else if (_savingsTransactions.isNotEmpty)
                              ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _savingsTransactions.length,
                                itemBuilder: (context, index) {
                                  return _buildTransactionItem(_savingsTransactions[index]);
                                },
                              )
                            else
                              Center(
                                child: Text(
                                  "No transactions to show",
                                  style: GoogleFonts.poppins(color: FinwiseTheme.textSecondary(context)),
                                ),
                              ),
                            const SizedBox(height: 30),
                            _buildActionButtons(),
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

  Widget _buildGoalCard(double progressPercent) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildStatLabel(Icons.track_changes, "Goal"),
              Text(
                _currentGoal > 0 ? "Rs ${_currentGoal.toStringAsFixed(2)}" : "No goal set",
                style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: FinwiseTheme.textPrimary(context)),
              ),
              const SizedBox(height: 20),
              _buildStatLabel(Icons.savings, "Amount Saved"),
              Text(
                "Rs ${_amountSaved.toStringAsFixed(2)}",
                style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: kTealGreen),
              ),
            ],
          ),
          _buildCircularProgress(progressPercent),
        ],
      ),
    );
  }

  Widget _buildCircularProgress(double percent) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 130,
          height: 130,
          decoration: BoxDecoration(
            color: kCategoryColor,
            borderRadius: BorderRadius.circular(35),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(widget.categoryIcon, color: Colors.white, size: 45),
              const SizedBox(height: 5),
              Text(
                widget.categoryName,
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        if (_currentGoal > 0)
          SizedBox(
            width: 105,
            height: 105,
            child: CircularProgressIndicator(
              value: percent,
              strokeWidth: 8,
              backgroundColor: Colors.white.withOpacity(0.3),
              valueColor: const AlwaysStoppedAnimation<Color>(kDeepBlue),
            ),
          )
        else
          SizedBox(
            width: 105,
            height: 105,
            child: CircularProgressIndicator(
              value: 0,
              strokeWidth: 8,
              backgroundColor: Colors.white.withOpacity(0.3),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.grey),
            ),
          ),
      ],
    );
  }

  Widget _buildStatLabel(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, color: FinwiseTheme.textSecondary(context), size: 16),
        const SizedBox(width: 5),
        Text(
          label,
          style: GoogleFonts.poppins(
            color: FinwiseTheme.textSecondary(context),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        _buildButton(
          label: "Add Savings",
          icon: Icons.add_circle_outline,
          onTap: () async {
            final added = await Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AddExpensesScreen()),
            );
            if (added == true) {
              await _loadTransactions();
            }
          },
        ),
        const SizedBox(height: 15),
        _buildButton(
          label: "Set Goal",
          icon: Icons.edit_outlined,
          onTap: () async {
            final updated = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => EditSavingsCategoryScreen(
                  category: {
                    'name': widget.categoryName,
                    'icon': _getIconName(widget.categoryIcon),
                    'goal': _currentGoal,
                  },
                ),
              ),
            );
            if (updated == true) {
              // Reload the goal from service
              final auth = AuthScope.of(context);
              final email = auth.currentUser?.email;
              if (email != null && mounted) {
                final categories = await SavingsService.instance.getAllSavingsCategories(email);
                final updatedCat = categories.firstWhere(
                  (c) => c['name'] == widget.categoryName,
                  orElse: () => {'goal': 0.0},
                );
                setState(() {
                  _currentGoal = (updatedCat['goal'] as double?) ?? 0.0;
                });
                await _loadTransactions();
              }
            }
          },
        ),
      ],
    );
  }

  Widget _buildButton({required String label, required IconData icon, required VoidCallback onTap}) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: kAccentPurple,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionItem(TransactionEntry entry) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Dismissible(
        key: Key(entry.id),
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
              MaterialPageRoute(builder: (context) => EditExpenseScreen(entry: entry)),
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
                color: FinwiseTheme.isDark(context) ? Colors.black.withOpacity(0.35) : Colors.black.withOpacity(0.05),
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
                _formatCurrency(entry.amount.abs()),
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: entry.amount > 0 ? Colors.green : Colors.red,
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
        backgroundColor: FinwiseTheme.cardOnForm(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          "Delete Transaction?",
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: FinwiseTheme.textPrimary(context),
          ),
        ),
        content: Text(
          "Are you sure you want to delete \"$title\"?",
          style: GoogleFonts.poppins(
            color: FinwiseTheme.textPrimary(context).withOpacity(0.85),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text("Cancel", style: GoogleFonts.poppins(color: FinwiseTheme.textSecondary(context))),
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

  String _formatCurrency(double amount) {
    return 'Rs ${amount.toStringAsFixed(2)}';
  }

  String _formatDateTime(DateTime dateTime) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${dateTime.day} ${months[dateTime.month - 1]}, ${dateTime.year}';
  }

  String _getIconName(IconData icon) {
    final switch_value = icon.codePoint;
    switch (switch_value) {
      case 0xf1b6:
        return 'flight_takeoff_rounded';
      case 0xe0ca:
        return 'vpn_key_outlined';
      case 0xf047:
        return 'directions_car_filled_rounded';
      case 0xe087:
        return 'favorite_border_rounded';
      case 0xf052:
        return 'school_rounded';
      case 0xf053:
        return 'sports_basketball_rounded';
      case 0xf04d:
        return 'shopping_cart_rounded';
      case 0xf04e:
        return 'apartment_rounded';
      default:
        return 'flight_takeoff_rounded';
    }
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
