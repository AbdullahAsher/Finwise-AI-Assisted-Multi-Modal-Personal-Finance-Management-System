import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/finwise_theme.dart';
import 'custom_nav_bar.dart';
import 'custom_chatbot_fab.dart';
import 'profile_home_screen.dart';
import 'dashboard_screen.dart';

enum InsightType { inflation, investment }

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  static const kDeepBlue = Color(0xFF191A4C);
  static const kAccentPurple = Color(0xFF5E5F92);

  InsightType selectedType = InsightType.inflation;

  double _inflationMonthly = 25000;
  double _inflationRatePct = 8;
  double _inflationYears = 5;

  late final TextEditingController _inflationMonthlyCtrl;
  late final TextEditingController _inflationRateCtrl;
  late final TextEditingController _inflationYearsCtrl;

  double _investPrincipal = 100000;
  double _investRatePct = 10;
  double _investYears = 7;
  /// Compounding periods per year (used in compound-interest calculation).
  int _investCompoundingPerYear = 12;

  late final TextEditingController _investPrincipalCtrl;
  late final TextEditingController _investRateCtrl;
  late final TextEditingController _investYearsCtrl;
  late final TextEditingController _investNCtrl;

  @override
  void initState() {
    super.initState();
    _inflationMonthlyCtrl = TextEditingController(text: _inflationMonthly.round().toString());
    _inflationRateCtrl = TextEditingController(text: _inflationRatePct.round().toString());
    _inflationYearsCtrl = TextEditingController(text: _inflationYears.round().toString());
    _investPrincipalCtrl = TextEditingController(text: _investPrincipal.round().toString());
    _investRateCtrl = TextEditingController(text: _investRatePct.round().toString());
    _investYearsCtrl = TextEditingController(text: _investYears.round().toString());
    _investNCtrl = TextEditingController(text: _investCompoundingPerYear.toString());
  }

  @override
  void dispose() {
    _inflationMonthlyCtrl.dispose();
    _inflationRateCtrl.dispose();
    _inflationYearsCtrl.dispose();
    _investPrincipalCtrl.dispose();
    _investRateCtrl.dispose();
    _investYearsCtrl.dispose();
    _investNCtrl.dispose();
    super.dispose();
  }

  static double? _parseDoubleInput(String raw) {
    final s = raw.trim().replaceAll(',', '');
    if (s.isEmpty) return null;
    return double.tryParse(s);
  }

  static int? _parseIntInput(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    return int.tryParse(s);
  }

  void _syncInflationInputsFromControllers() {
    setState(() {
      final m = _parseDoubleInput(_inflationMonthlyCtrl.text) ?? 0;
      final r = _parseDoubleInput(_inflationRateCtrl.text) ?? 0;
      final y = _parseDoubleInput(_inflationYearsCtrl.text) ?? 0;
      _inflationMonthly = m.clamp(0, 100000000);
      _inflationRatePct = r.clamp(0, 1000);
      _inflationYears = y.clamp(0, 200);
    });
  }

  void _syncInvestmentInputsFromControllers() {
    setState(() {
      final p = _parseDoubleInput(_investPrincipalCtrl.text) ?? 0;
      final r = _parseDoubleInput(_investRateCtrl.text) ?? 0;
      final y = _parseDoubleInput(_investYearsCtrl.text) ?? 0;
      final nParsed = _parseIntInput(_investNCtrl.text);
      _investPrincipal = p.clamp(0, 100000000);
      _investRatePct = r.clamp(0, 1000);
      _investYears = y.clamp(0, 200);
      _investCompoundingPerYear = (nParsed == null || nParsed < 1) ? 1 : nParsed.clamp(1, 365);
    });
  }

  Widget _buildInsightNumericField(
    BuildContext context, {
    required String label,
    required TextEditingController controller,
    String? hint,
    String? suffixText,
    bool integerOnly = false,
    required VoidCallback onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: FinwiseTheme.textPrimary(context)),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: false),
          inputFormatters: [
            if (integerOnly) FilteringTextInputFormatter.digitsOnly else FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          onChanged: (_) => onChanged(),
          decoration: InputDecoration(
            hintText: hint,
            suffixText: suffixText,
            filled: true,
            fillColor: FinwiseTheme.isDark(context) ? const Color(0xFF1A1A30) : const Color(0xFFF5F5FA),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
          style: GoogleFonts.poppins(color: FinwiseTheme.textPrimary(context)),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      bottomNavigationBar: const CustomBottomNavBar(selectedIndex: 4),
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
                _buildAppBar(),
                const SizedBox(height: 16),
                _buildToggleTabs(),
                const SizedBox(height: 20),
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
                    child: ClipRRect(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(60),
                        topRight: Radius.circular(60),
                      ),
                      child: _fadeIn(child: _buildContentArea()),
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
            onTap: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const DashboardScreen()),
            ),
            child: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          Text(
            'Insights',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 20,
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

  Widget _buildToggleTabs() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25),
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.2),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            _buildTabItem('Inflation', InsightType.inflation),
            _buildTabItem('Investment', InsightType.investment),
          ],
        ),
      ),
    );
  }

  Widget _buildTabItem(String label, InsightType type) {
    final isSelected = selectedType == type;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (selectedType == type) {
            return;
          }
          setState(() => selectedType = type);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.poppins(
                color: isSelected ? kDeepBlue : Colors.white70,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                fontSize: 15,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContentArea() {
    final title = selectedType == InsightType.inflation ? 'Inflation estimate' : 'Compound growth';
    final subtitle = selectedType == InsightType.inflation
        ? 'Enter today\'s monthly cost, an annual inflation rate you choose, and years ahead—illustrative only.'
        : 'Project a lump sum with compound returns—educational, not advice or a guarantee.';

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(30, 30, 30, 140),
      children: [
        Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: FinwiseTheme.textPrimary(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: GoogleFonts.poppins(
              color: FinwiseTheme.textSecondary(context),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 20),
          if (selectedType == InsightType.inflation) _buildInflationCard(context) else _buildInvestmentCard(context),
          const SizedBox(height: 16),
          // Text(
          //   'Figures are calculated on your device. They are not from a live market or inflation API.',
          //   style: GoogleFonts.poppins(fontSize: 11, color: FinwiseTheme.textSecondary(context)),
          // ),
        ],
      )],
    );
  }

  Widget _buildInflationCard(BuildContext context) {
    final rAnnual = _inflationRatePct / 100;
    final futureMonthly = _inflationMonthly * math.pow(1 + rAnnual, _inflationYears);
    final increase = futureMonthly - _inflationMonthly;
    final card = FinwiseTheme.cardOnForm(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: FinwiseTheme.isDark(context) ? Colors.black.withOpacity(0.35) : kDeepBlue.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildInsightNumericField(
            context,
            label: 'Monthly cost today (Rs)',
            controller: _inflationMonthlyCtrl,
            hint: 'e.g. 25000',
            suffixText: 'Rs',
            onChanged: _syncInflationInputsFromControllers,
          ),
          _buildInsightNumericField(
            context,
            label: 'Annual inflation (%)',
            controller: _inflationRateCtrl,
            hint: 'e.g. 8',
            suffixText: '%',
            onChanged: _syncInflationInputsFromControllers,
          ),
          _buildInsightNumericField(
            context,
            label: 'Years ahead',
            controller: _inflationYearsCtrl,
            hint: 'e.g. 5',
            suffixText: 'yr',
            onChanged: _syncInflationInputsFromControllers,
          ),
          const Divider(height: 28),
          Text(
            'Rough monthly cost after ${_inflationYears.round()} years',
            style: GoogleFonts.poppins(fontSize: 13, color: FinwiseTheme.textSecondary(context)),
          ),
          const SizedBox(height: 6),
          Text(
            'Rs ${futureMonthly.toStringAsFixed(0)}',
            style: GoogleFonts.poppins(fontSize: 26, fontWeight: FontWeight.bold, color: const Color(0xFF00A88A)),
          ),
          const SizedBox(height: 8),
          Text(
            'Increase vs today: Rs ${increase.toStringAsFixed(0)}',
            style: GoogleFonts.poppins(fontSize: 13, color: FinwiseTheme.textSecondary(context)),
          ),
        ],
      ),
    );
  }

  static double _compoundAmount(double principal, double annualRate, int periodsPerYear, double years) {
    if (principal <= 0) return 0;
    final n = periodsPerYear < 1 ? 1 : periodsPerYear;
    final base = 1 + annualRate / n;
    return principal * math.pow(base, n * years);
  }

  Widget _buildInvestmentCard(BuildContext context) {
    final r = _investRatePct / 100;
    final n = _investCompoundingPerYear < 1 ? 1 : _investCompoundingPerYear;
    final fv = _compoundAmount(_investPrincipal, r, n, _investYears);
    final gain = fv - _investPrincipal;
    final card = FinwiseTheme.cardOnForm(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: FinwiseTheme.isDark(context) ? Colors.black.withOpacity(0.35) : kDeepBlue.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildInsightNumericField(
            context,
            label: 'Starting amount (Rs)',
            controller: _investPrincipalCtrl,
            hint: 'e.g. 100000',
            suffixText: 'Rs',
            onChanged: _syncInvestmentInputsFromControllers,
          ),
          _buildInsightNumericField(
            context,
            label: 'Annual return (%)',
            controller: _investRateCtrl,
            hint: 'e.g. 10',
            suffixText: '%',
            onChanged: _syncInvestmentInputsFromControllers,
          ),
          _buildInsightNumericField(
            context,
            label: 'Years invested',
            controller: _investYearsCtrl,
            hint: 'e.g. 7',
            suffixText: 'yr',
            onChanged: _syncInvestmentInputsFromControllers,
          ),
          _buildInsightNumericField(
            context,
            label: 'Compounding frequency (per year)',
            controller: _investNCtrl,
            hint: 'e.g. 12',
            integerOnly: true,
            onChanged: _syncInvestmentInputsFromControllers,
          ),
          const Divider(height: 28),
          Text(
            'Estimated balance',
            style: GoogleFonts.poppins(fontSize: 13, color: FinwiseTheme.textSecondary(context)),
          ),
          const SizedBox(height: 6),
          Text(
            'Rs ${fv.toStringAsFixed(0)}',
            style: GoogleFonts.poppins(fontSize: 26, fontWeight: FontWeight.bold, color: const Color(0xFF5E5F92)),
          ),
          const SizedBox(height: 8),
          Text(
            'Gain vs principal: Rs ${gain.toStringAsFixed(0)}',
            style: GoogleFonts.poppins(fontSize: 13, color: FinwiseTheme.textSecondary(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedBubble({
    required double left,
    required double top,
    required double size,
    required List<Color> colors,
  }) {
    return Positioned(
      left: left,
      top: top,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 1500),
        curve: Curves.elasticOut,
        builder: (context, value, child) => Transform.scale(
          scale: value,
          alignment: Alignment.center,
          child: child,
        ),
        child: Opacity(
          opacity: 0.50,
          child: Container(
            width: size,
            height: size,
            decoration: ShapeDecoration(
              gradient: LinearGradient(colors: colors),
              shape: const OvalBorder(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _fadeIn({required Widget child}) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOut,
      builder: (context, value, widgetChild) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - value)),
          child: widgetChild,
        ),
      ),
      child: child,
    );
  }
}
