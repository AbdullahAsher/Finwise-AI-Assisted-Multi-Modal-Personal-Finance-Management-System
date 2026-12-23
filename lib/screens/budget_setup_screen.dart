import 'package:flutter/material.dart';
import '../theme/finwise_theme.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../services/budget_service.dart';
import '../services/transaction_service.dart';
import '../services/category_service.dart';
import '../services/savings_service.dart';

class BudgetSetupScreen extends StatefulWidget {
  const BudgetSetupScreen({super.key});

  @override
  State<BudgetSetupScreen> createState() => _BudgetSetupScreenState();
}

class _BudgetSetupScreenState extends State<BudgetSetupScreen> {
  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);

  double totalIncome = 0.0;
  final TextEditingController _incomeController = TextEditingController();

  String? _incomeError;
  bool _showAdjustmentSuggestion = false;
  bool _isSaving = false;
  BudgetData? _loadedBudget;

  // Storing controllers in a map to track category allocations
  final Map<String, TextEditingController> _controllers = {};
  
  List<Map<String, dynamic>> categories = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCategories();
      _loadBudget();
    });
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
    
    // Load regular categories (excluding Savings)
    final allCategories = await CategoryService.instance.getAllCategories(email);
    final filteredCategories = allCategories.where((cat) => cat['name'] != 'Savings').toList();
    
    // Load savings categories
    final savingsCategories = await SavingsService.instance.getAllSavingsCategories(email);
    
    // Convert savings categories icon strings to IconData
    final convertedSavingsCategories = savingsCategories.map((savingsCat) {
      final iconName = savingsCat['icon'] as String?;
      IconData iconData = Icons.savings; // default
      
      if (iconName != null) {
        // Get the icon code from the iconMap
        final iconCode = SavingsService.instance.iconMap[iconName];
        if (iconCode != null) {
          iconData = IconData(iconCode, fontFamily: 'MaterialIcons');
        }
      }
      
      return {
        ...savingsCat,
        'icon': iconData, // Replace string with IconData
      };
    }).toList();
    
    // Combine both
    final combinedCategories = [...filteredCategories, ...convertedSavingsCategories];
    
    if (!mounted) return;
    
    setState(() {
      categories = combinedCategories;
      // Initialize controllers for each category
      for (var cat in categories) {
        final name = cat['name'] as String;
        final savedValue = _loadedBudget?.allocations[name];
        _controllers.putIfAbsent(
          name,
          () => TextEditingController(
            text: (savedValue ?? 0).toStringAsFixed(savedValue == null ? 0 : 0),
          ),
        );
        if (savedValue != null) {
          _controllers[name]!.text = savedValue.toStringAsFixed(0);
        }
      }
    });
  }

  @override
  void dispose() {
    _incomeController.dispose();
    for (var controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadBudget() async {
    final auth = AuthScope.of(context);
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      return;
    }

    final saved = await BudgetService.instance.loadForUser(email);
    if (saved == null) {
      return;
    }

    setState(() {
      _loadedBudget = saved;
      totalIncome = saved.monthlyIncome;
      _incomeController.text = saved.monthlyIncome.toStringAsFixed(2);
      saved.allocations.forEach((key, value) {
        if (_controllers.containsKey(key)) {
          _controllers[key]!.text = value.toStringAsFixed(0);
        }
      });
    });
  }

  bool _validateBudget() {
    final income = double.tryParse(_incomeController.text);
    if (income == null || income <= 0) {
      setState(() {
        _incomeError = 'Please enter a valid monthly income greater than 0.';
      });
      return false;
    }
    setState(() {
      _incomeError = null;
      totalIncome = income;
    });
    return true;
  }

  void _applySuggestedAdjustments() {
    if (totalIncome <= 0 || _totalAllocated <= 0) return;
    final scale = totalIncome / _totalAllocated;
    for (final entry in _controllers.entries) {
      final current = double.tryParse(entry.value.text) ?? 0;
      entry.value.text = (current * scale).toStringAsFixed(0);
    }
    setState(() {
      _showAdjustmentSuggestion = false;
    });
  }

  Future<void> _saveBudget() async {
    final auth = AuthScope.of(context);
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) return;

    if (!_validateBudget()) return;

    if (_remaining < 0) {
      setState(() => _showAdjustmentSuggestion = true);
      return;
    }

    final allocations = <String, double>{};
    _controllers.forEach((key, controller) {
      allocations[key] = double.tryParse(controller.text) ?? 0.0;
    });

    final budget = BudgetData(
      monthlyIncome: totalIncome,
      allocations: allocations,
    );

    setState(() => _isSaving = true);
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

    if (!mounted) return;
    setState(() {
      _isSaving = false;
      _loadedBudget = budget;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Budget plan saved successfully.',
          style: GoogleFonts.poppins(),
        ),
      ),
    );

    if (!mounted) return;
    Navigator.pop(context, true);
  }

  double get _totalAllocated {
    double total = 0;
    _controllers.forEach((key, controller) {
      total += double.tryParse(controller.text) ?? 0;
    });
    return total;
  }

  double get _remaining {
    return totalIncome - _totalAllocated;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Background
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

          // 2. CONTENT
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildAppBar(),
                _buildIncomeHeader(),
                const SizedBox(height: 20),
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
                    child: Column(
                      children: [
                        _buildRemainingIndicator(),
                        if (_showAdjustmentSuggestion) _buildAdjustmentSuggestion(),
                        if (_incomeError != null) _buildIncomeError(),
                        Expanded(
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(25, 10, 25, 100),
                            physics: const BouncingScrollPhysics(),
                            itemCount: categories.length,
                            itemBuilder: (context, index) {
                              return _buildCategoryRow(categories[index]);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                _buildSaveButton(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncomeError() {
    return Container(
      margin: const EdgeInsets.fromLTRB(25, 0, 25, 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: Colors.red, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(_incomeError!, style: GoogleFonts.poppins(fontSize: 13, color: Colors.red.shade800, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  Widget _buildAdjustmentSuggestion() {
    return Container(
      margin: const EdgeInsets.fromLTRB(25, 10, 25, 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.orange.shade700, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Allocations exceed income by Rs ${(-_remaining).toStringAsFixed(0)}",
                  style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: FinwiseTheme.textPrimary(context)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            "Apply suggested adjustments to proportionally reduce category amounts to fit your income.",
            style: GoogleFonts.poppins(fontSize: 12, color: FinwiseTheme.textPrimary(context).withValues(alpha: 0.8)),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              ElevatedButton.icon(
                onPressed: _applySuggestedAdjustments,
                icon: const Icon(Icons.tune, size: 18),
                label: const Text("Apply Adjustments"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(width: 10),
              TextButton(
                onPressed: () => setState(() => _showAdjustmentSuggestion = false),
                child: Text("Dismiss", style: GoogleFonts.poppins(color: FinwiseTheme.textPrimary(context), fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildIncomeHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: _incomeError != null ? Colors.red : Colors.white.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.account_balance_wallet_outlined, color: Colors.white, size: 30),
            const SizedBox(width: 15),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Monthly Income", style: GoogleFonts.poppins(color: Colors.white70, fontSize: 12)),
                SizedBox(
                  width: 150,
                  child: TextField(
                    controller: _incomeController,
                    onChanged: (val) {
                      setState(() {
                        totalIncome = double.tryParse(val) ?? 0;
                        _incomeError = null;
                        _showAdjustmentSuggestion = false;
                      });
                    },
                    keyboardType: TextInputType.number,
                    style: GoogleFonts.poppins(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                    decoration: const InputDecoration(
                      prefixText: "Rs ",
                      prefixStyle: TextStyle(color: Colors.white),
                      border: InputBorder.none,
                      hintText: "0.00",
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRemainingIndicator() {
    bool isOver = _remaining < 0;
    return Container(
      margin: const EdgeInsets.only(top: 30, left: 25, right: 25, bottom: 10),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
      decoration: BoxDecoration(
        color: isOver ? Colors.red.withValues(alpha: 0.1) : kTealGreen.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isOver ? Colors.red : kTealGreen, width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            isOver ? "Over Allocated" : "Remaining to Allocate",
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: isOver ? Colors.red : FinwiseTheme.textPrimary(context)),
          ),
          Text(
            "Rs ${_remaining.toStringAsFixed(0)}",
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 18, color: isOver ? Colors.red : FinwiseTheme.textPrimary(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryRow(Map<String, dynamic> category) {
    String name = category['name'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        decoration: BoxDecoration(
          color: FinwiseTheme.cardOnForm(context),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: FinwiseTheme.isDark(context)
                  ? Colors.black.withValues(alpha: 0.35)
                  : Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: FinwiseTheme.formBg(context), borderRadius: BorderRadius.circular(15)),
              child: Icon(category['icon'], color: FinwiseTheme.textPrimary(context), size: 24),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Text(name, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: FinwiseTheme.textPrimary(context))),
            ),
            SizedBox(
              width: 100,
              child: TextField(
                controller: _controllers[name],
                onChanged: (_) => setState(() {}),
                keyboardType: TextInputType.number,
                textAlign: TextAlign.right,
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: FinwiseTheme.textPrimary(context)),
                decoration: const InputDecoration(
                  prefixText: "Rs ",
                  border: InputBorder.none,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSaveButton() {
    return Container(
      color: FinwiseTheme.formBg(context),
      padding: const EdgeInsets.fromLTRB(25, 15, 25, 40),
      child: ElevatedButton(
        onPressed: _isSaving
            ? null
            : () async {
                HapticFeedback.mediumImpact();
                await _saveBudget();
              },
        style: ElevatedButton.styleFrom(
          backgroundColor: kDeepBlue,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 60),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        ),
        child: _isSaving
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white,
                ),
              )
            : Text(
                "Save Budget Plan",
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }

  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () => Navigator.maybePop(context)),
          Text("Budget Setup", style: GoogleFonts.poppins(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600)),
          IconButton(
            icon: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check, color: Colors.white),
            onPressed: _isSaving
                ? null
                : () async {
                    HapticFeedback.mediumImpact();
                    await _saveBudget();
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedBubble({required double left, required double top, required double size}) {
    return Positioned(
      left: left, top: top,
      child: Opacity(
        opacity: 0.4,
        child: Container(
          width: size, height: size,
          decoration: const ShapeDecoration(
            gradient: LinearGradient(colors: [kDeepBlue, Color(0xFF3A3CB2)]),
            shape: OvalBorder(),
          ),
        ),
      ),
    );
  }
}
