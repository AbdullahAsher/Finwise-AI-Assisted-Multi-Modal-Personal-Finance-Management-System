import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/finwise_theme.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'custom_nav_bar.dart';
import 'custom_chatbot_fab.dart';
import 'add_expenses_screen.dart';
import 'edit_expense_screen.dart';
import 'profile_home_screen.dart';
import '../services/auth_service.dart';
import '../services/transaction_service.dart';
import '../viewmodels/dashboard_viewmodel.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => DashboardViewModel(AuthScope.of(context))..loadData(),
      child: const _DashboardView(),
    );
  }
}

class _DashboardView extends StatelessWidget {
  const _DashboardView();

  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);
  static const kAccentPurple = Color(0xFF5E5F92);
  static const kDarkCard = Color(0xFF191A4C);

  @override
  Widget build(BuildContext context) {
    return Consumer<DashboardViewModel>(
      builder: (context, vm, _) {
        final visibleTransactions = vm.filteredTransactions;
        return Scaffold(
          extendBody: true,
          bottomNavigationBar: const CustomBottomNavBar(selectedIndex: 0),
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
              _buildAnimatedBubble(
                left: -329,
                top: -446,
                size: 700,
                colors: [const Color(0xFF191A4C), const Color(0xFF2A2B7F), const Color(0xFF3A3CB2)],
              ),
              _buildAnimatedBubble(
                left: -225,
                top: -342,
                size: 492,
                colors: [const Color(0xFF9599D3), const Color(0xFF6C71B3), const Color(0xFF444993)],
              ),
              SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    _buildHeader(context),
                    const SizedBox(height: 20),
                    _buildBalanceSection(context, vm),
                    const SizedBox(height: 15),
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: FinwiseTheme.formBg(context),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(60),
                            topRight: Radius.circular(60),
                          ),
                        ),
                        child: _fadeIn(
                          delay: 200,
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.symmetric(horizontal: 25),
                            child: Column(
                              children: [
                                const SizedBox(height: 30),
                                _buildSummaryCard(vm),
                                const SizedBox(height: 25),
                                _buildPeriodToggle(context, vm),
                                const SizedBox(height: 20),
                                if (vm.isLoading)
                                  const SizedBox(height: 80)
                                else if (visibleTransactions.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 20),
                                    child: Text(
                                      "No transactions to show",
                                      style: GoogleFonts.poppins(color: FinwiseTheme.textSecondary(context)),
                                    ),
                                  )
                                else
                                  ...visibleTransactions.map(
                                    (entry) => _buildTransactionItem(
                                      _iconForCategory(entry.category),
                                      entry.title,
                                      formatTransactionDateTime(entry.dateTime),
                                      entry.category,
                                      formatTransactionAmount(entry.amount),
                                      _colorForCategory(entry.category),
                                      context: context,
                                      vm: vm,
                                      entry: entry,
                                      isPositive: entry.amount >= 0,
                                    ),
                                  ),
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
          floatingActionButton: const CustomChatbotFAB(),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Hi, Welcome Back", style: GoogleFonts.poppins(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              // Text("Good Morning", style: GoogleFonts.poppins(color: Colors.white70, fontSize: 14)),
            ],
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

  Widget _buildBalanceSection(BuildContext context, DashboardViewModel vm) {
    final totalIncome = vm.totalIncome;
    final totalExpense = vm.totalExpenses;
    final balance = vm.balance;
    final usagePercent = vm.monthlyIncome > 0 ? (totalExpense / vm.monthlyIncome).clamp(0.0, 1.0) : 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildBalanceText("Total Balance", _formatCurrency(balance, signed: true)),
              _buildBalanceText("Total Expense", _formatCurrency(totalExpense, signed: true), isExpense: true),
            ],
          ),
          const SizedBox(height: 20),

          // PROGRESS BAR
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
                  widthFactor: usagePercent.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      vm.monthlyIncome > 0 ? "${(usagePercent * 100).round()}%" : "",
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // INSIGHT TEXT
          Row(
            children: [
              Icon(vm.monthlyIncome > 0 ? Icons.check_box : Icons.check_box_outlined, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  vm.monthlyIncome > 0
                      ? "${(usagePercent * 100).round()}% Of Your Income has been used!"
                      : "Set a monthly income to track spending.",
                  style: GoogleFonts.poppins(color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          ElevatedButton(
            onPressed: () async {
              final added = await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AddExpensesScreen()),
              );
              if (added == true) {
                await vm.loadData();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: kAccentPurple,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              minimumSize: const Size(200, 45),
            ),
            child: Text("Add Expenses", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceText(String label, String amount, {bool isExpense = false}) {
    return Column(
      crossAxisAlignment: isExpense ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(isExpense ? Icons.arrow_downward : Icons.arrow_upward, size: 14, color: Colors.white70),
            Text(" $label", style: GoogleFonts.poppins(color: Colors.white70, fontSize: 12)),
          ],
        ),
        Text(amount, style: GoogleFonts.poppins(color: isExpense ? Colors.cyanAccent : Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildSummaryCard(DashboardViewModel vm) {
    final revenueLastWeek = vm.revenueLastWeek;
    final expensesLastWeek = vm.expensesLastWeek;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: kDarkCard, borderRadius: BorderRadius.circular(35)),
      child: Row(
        children: [
          _buildGoalCircle(),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              children: [
                _buildSmallStat("Revenue Last Week", _formatCurrency(revenueLastWeek)),
                const Divider(color: Colors.white24),
                _buildSmallStat("Expenses Last Week", _formatCurrency(expensesLastWeek, signed: true), isNegative: true),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildPeriodToggle(BuildContext context, DashboardViewModel vm) {
    return Container(
      height: 60,
      decoration: BoxDecoration(color: const Color(0xFF53558A), borderRadius: BorderRadius.circular(30)),
      child: Row(
        children: ['Daily', 'Weekly', 'Monthly'].map((period) {
          bool isSelected = vm.selectedPeriod == period;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                vm.setSelectedPeriod(period);
              },
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF2F206C) : Colors.transparent,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  period,
                  style: GoogleFonts.poppins(color: isSelected ? Colors.white : FinwiseTheme.textPrimary(context), fontWeight: FontWeight.w600),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTransactionItem(IconData icon, String title, String time, String category, String amount, Color color, {required BuildContext context, required DashboardViewModel vm, TransactionEntry? entry, bool isPositive = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Dismissible(
        key: Key('$title$time'),
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            if (entry == null) {
              await _showDeleteDialog(title, context);
              return false;
            }
            final confirmed = await _showDeleteDialog(title, context);
            if (confirmed != true) {
              return false;
            }
            await vm.deleteTransaction(entry);
            return false;
          } else if (direction == DismissDirection.endToStart) {
            if (entry == null) {
              return false;
            }
            final updated = await Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => EditExpenseScreen(entry: entry)),
            );
            if (updated == true) {
              await vm.loadData();
            }
            return false;
          }
          return false;
        },
        background: _buildSwipeBackground(
          color: const Color(0xFFFF8585),
          icon: Icons.delete_outline_rounded,
          alignment: Alignment.centerLeft,
        ),
        secondaryBackground: _buildSwipeBackground(
          color: kAccentPurple.withOpacity(0.9),
          icon: Icons.edit_note_rounded,
          alignment: Alignment.centerRight,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          decoration: BoxDecoration(
            color: FinwiseTheme.cardOnForm(context),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: kDeepBlue.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: color.withOpacity(0.6), shape: BoxShape.circle),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 15),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14, color: FinwiseTheme.textPrimary(context))),
                    Text(time, style: GoogleFonts.poppins(fontSize: 10, color: FinwiseTheme.textSecondary(context), fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
              Container(
                height: 30,
                width: 1,
                color: FinwiseTheme.textSecondary(context).withOpacity(0.25),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Text(
                  category,
                  style: GoogleFonts.poppins(fontSize: 12, color: FinwiseTheme.textSecondary(context), fontWeight: FontWeight.w500),
                ),
              ),
              Text(
                amount,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: isPositive ? kTealGreen : const Color(0xFF3EC5BE),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSwipeBackground({required Color color, required IconData icon, required Alignment alignment}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 25),
      alignment: alignment,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      child: Icon(icon, color: Colors.white, size: 28),
    );
  }

  IconData _iconForCategory(String category) {
    switch (category) {
      case 'Income':
        return Icons.payments;
      case 'Food':
        return Icons.restaurant;
      case 'Transport':
        return Icons.directions_bus;
      case 'Medicine':
        return Icons.medical_services;
      case 'Groceries':
        return Icons.shopping_bag;
      case 'Rent':
        return Icons.vpn_key;
      case 'Gifts':
        return Icons.card_giftcard;
      case 'Savings':
        return Icons.savings;
      case 'Entertainment':
        return Icons.confirmation_number;
      default:
        return Icons.receipt_long;
    }
  }

  Color _colorForCategory(String category) {
    switch (category) {
      case 'Income':
        return const Color(0xFF81C9CC);
      case 'Food':
        return const Color(0xFF81C9CC);
      case 'Transport':
        return const Color(0xFF3EC5BE);
      case 'Medicine':
        return const Color(0xFF0F78A2);
      case 'Groceries':
        return const Color(0xFF3EC5BE);
      case 'Rent':
        return const Color(0xFF0F78A2);
      case 'Gifts':
        return const Color(0xFF81C9CC);
      case 'Savings':
        return const Color(0xFF81C9CC);
      case 'Entertainment':
        return const Color(0xFF5E5F92);
      default:
        return const Color(0xFF5E5F92);
    }
  }

  Future<bool?> _showDeleteDialog(String title, BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: FinwiseTheme.cardOnForm(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        title: Text("Delete Transaction", textAlign: TextAlign.center, style: GoogleFonts.poppins(color: FinwiseTheme.textPrimary(context), fontWeight: FontWeight.bold, fontSize: 18)),
        content: Text("Are you sure you want to delete '$title'?", textAlign: TextAlign.center, style: GoogleFonts.poppins(color: FinwiseTheme.textPrimary(context).withOpacity(0.7), fontSize: 13)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text("Cancel", style: GoogleFonts.poppins(color: kAccentPurple))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text("Delete", style: TextStyle(color: Colors.redAccent))),
        ],
      ),
    );
  }

  Widget _buildGoalCircle() { return Container(width: 80, height: 80, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.cyanAccent, width: 3)), child: const Center(child: Icon(Icons.directions_car, color: Colors.white, size: 35))); }
  Widget _buildSmallStat(String label, String val, {bool isNegative = false}) { return Column(children: [Text(label, style: GoogleFonts.poppins(color: Colors.white70, fontSize: 11)), Text(val, style: GoogleFonts.poppins(color: isNegative ? Colors.cyanAccent : Colors.white, fontWeight: FontWeight.bold))]); }

  String _formatCurrency(double amount, {bool signed = false}) {
    final value = amount.abs().toStringAsFixed(2);
    if (signed) {
      final sign = amount < 0 ? '-' : '';
      return '$sign Rs $value';
    }
    return 'Rs $value';
  }
  
  Widget _fadeIn({required Widget child, int delay = 0}) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutQuart,
      builder: (context, value, child) => Opacity(opacity: value, child: Transform.translate(offset: Offset(0, 30 * (1 - value)), child: child)),
      child: child,
    );
  }

  Widget _buildAnimatedBubble({required double left, required double top, required double size, required List<Color> colors}) {
    return Positioned(
      left: left, top: top,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 1500),
        curve: Curves.elasticOut,
        builder: (context, value, child) => Transform.scale(scale: value, alignment: Alignment.center, child: child),
        child: Opacity(opacity: 0.50, child: Container(width: size, height: size, decoration: const ShapeDecoration(gradient: LinearGradient(colors: [Color(0xFF191A4C), Color(0xFF3A3CB2)]), shape: OvalBorder()))),
      ),
    );
  }
}