import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:printing/printing.dart';

import '../services/auth_service.dart';
import '../services/budget_service.dart';
import '../services/report_pdf_service.dart';
import '../services/transaction_service.dart';
import '../theme/finwise_theme.dart';
import 'add_expenses_screen.dart';
import 'custom_chatbot_fab.dart';
import 'custom_nav_bar.dart';
import 'dashboard_screen.dart';
import 'profile_home_screen.dart';

class AnalysisScreen extends StatefulWidget {
  const AnalysisScreen({super.key});

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);
  static const kAccentPurple = Color(0xFF5E5F92);
  static const kGraphTeal = Color(0xFF0077B6);
  static const _progressBarLabelOnTrack = Color(0xFF052224);
  static const List<Color> _chartPalette = [
    kTealGreen,
    kGraphTeal,
    kAccentPurple,
    Color(0xFF81C9CC),
    Color(0xFF3EC5BE),
    Color(0xFF0F78A2),
    Color(0xFFF4A261),
    Color(0xFFE76F51),
  ];

  String selectedPeriod = 'Daily';
  List<TransactionEntry> _transactions = [];
  bool _isLoading = true;
  bool _isExportingPdf = false;
  double _monthlyIncome = 0.0;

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
        _transactions = [];
        _isLoading = false;
      });
      return;
    }

    final list = await TransactionService.instance.loadForUser(email);
    list.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    if (!mounted) return;

    setState(() {
      _transactions = list;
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
    if (!mounted) return;

    setState(() {
      _monthlyIncome = saved?.monthlyIncome ?? 0.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      bottomNavigationBar: const CustomBottomNavBar(selectedIndex: 1),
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
                    child: _fadeIn(
                      delay: 200,
                      child: _isLoading
                          ? const Center(child: CircularProgressIndicator())
                          : SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 25,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 30),
                                  _buildPeriodToggle(),
                                  const SizedBox(height: 24),
                                  _buildSummaryReportCard(),
                                  const SizedBox(height: 14),
                                  _buildExportReportButton(),
                                  const SizedBox(height: 24),
                                  _buildBarChartCard(),
                                  const SizedBox(height: 24),
                                  _buildPieChartCard(),
                                  const SizedBox(height: 24),
                                  _buildTrendCard(),
                                  const SizedBox(height: 30),
                                  _buildIncomeExpenseRow(),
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
            onTap: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const DashboardScreen()),
            ),
            child: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          Text(
            'Analysis',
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
    final usagePercent = _monthlyIncome > 0
        ? (totalExpense / _monthlyIncome).clamp(0.0, 1.0)
        : 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 10),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildMiniStat(
                'Total Balance',
                _formatCurrency(totalBalance, signed: true),
                Icons.outbox,
              ),
              Container(width: 1, height: 40, color: Colors.white30),
              _buildMiniStat(
                'Total Expense',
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
                      '${(usagePercent * 100).round()}%',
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
                    _formatCurrency(_monthlyIncome),
                    style: GoogleFonts.poppins(
                      color: _progressBarLabelOnTrack,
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
              const Icon(
                Icons.check_box_outlined,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                _monthlyIncome > 0
                    ? '${(usagePercent * 100).round()}% Of Your Income has been used!'
                    : 'Set a monthly income to track spending.',
                style: GoogleFonts.poppins(color: Colors.white, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () async {
              final added = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AddExpensesScreen(),
                ),
              );
              if (added == true && mounted) {
                await _loadTransactions();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: kAccentPurple,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              minimumSize: const Size(200, 45),
              elevation: 0,
            ),
            child: Text(
              'Add Expenses',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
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

  Widget _buildPeriodToggle() {
    return Container(
      height: 60,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFF5E5F92),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        children: ['Daily', 'Weekly', 'Monthly', 'Year'].map((period) {
          final isSelected = selectedPeriod == period;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                HapticFeedback.selectionClick();
                selectedPeriod = period;
              }),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF2F206C)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(25),
                ),
                child: Text(
                  period,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSummaryReportCard() {
    final summary = _buildSummaryReport();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: FinwiseTheme.isDark(context)
              ? [const Color(0xFF21305B), const Color(0xFF10203A)]
              : [const Color(0xFFE8F4FF), const Color(0xFFD7F7F0)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.insights_rounded,
                  color: FinwiseTheme.isDark(context)
                      ? Colors.white
                      : kDeepBlue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Summary Report',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: FinwiseTheme.isDark(context)
                        ? Colors.white
                        : kDeepBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            summary.headline,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: FinwiseTheme.isDark(context) ? Colors.white : kDeepBlue,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            summary.body,
            style: GoogleFonts.poppins(
              fontSize: 13,
              height: 1.5,
              color: FinwiseTheme.isDark(context)
                  ? Colors.white70
                  : kDeepBlue.withValues(alpha: 0.82),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExportReportButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _isExportingPdf ? null : _downloadMonthlyReportPdf,
        icon: _isExportingPdf
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.picture_as_pdf_rounded),
        label: Text(
          _isExportingPdf ? 'Preparing PDF...' : 'Download Monthly Report PDF',
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: kDeepBlue,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
    );
  }

  Future<void> _downloadMonthlyReportPdf() async {
    setState(() => _isExportingPdf = true);
    try {
      final result = await ReportPdfService.instance.exportMonthlyReport(
        periodLabel: selectedPeriod,
        transactions: _filterTransactionsByPeriod(),
        monthlyIncome: _monthlyIncome,
      );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => _PdfPreviewScreen(
            fileName: result.fileName,
            pdfBytes: result.bytes,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not export report PDF: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isExportingPdf = false);
      }
    }
  }

  Widget _buildBarChartCard() {
    final entries = _sortedCategoryEntries;
    final hasRealData = entries.isNotEmpty;
    final maxVal = entries.isEmpty
        ? 1.0
        : entries.map((entry) => entry.value).reduce((a, b) => a > b ? a : b);

    return _buildCardShell(
      title: 'Income & Expenses',
      subtitle: 'Top categories for $selectedPeriod',
      child: Column(
        children: [
          SizedBox(
            height: 220,
            width: double.infinity,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxVal * 1.2,
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => kDeepBlue,
                    tooltipRoundedRadius: 8,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      if (entries.isEmpty) return null;
                      final xi = group.x.toInt();
                      if (xi < 0 || xi >= entries.length) return null;
                      final cat = entries[xi].key;
                      final val = rod.toY;
                      return BarTooltipItem(
                        '$cat\nRs ${val.toStringAsFixed(0)}',
                        TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontFamily: GoogleFonts.poppins().fontFamily,
                        ),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      reservedSize: 28,
                      getTitlesWidget: (value, meta) {
                        if (value.toInt() >= 0 &&
                            value.toInt() < entries.length) {
                          final label = entries[value.toInt()].key;
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              label.length > 6
                                  ? '${label.substring(0, 5)}..'
                                  : label,
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                color: FinwiseTheme.textPrimary(context),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      getTitlesWidget: (value, meta) => Text(
                        value >= 1000
                            ? '${(value / 1000).toStringAsFixed(0)}k'
                            : value.toStringAsFixed(0),
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          color: FinwiseTheme.textSecondary(context),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: maxVal > 0 ? maxVal / 4 : 1,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: FinwiseTheme.isDark(context)
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.grey.shade200,
                    strokeWidth: 1,
                  ),
                ),
                barGroups: entries.asMap().entries.map((entry) {
                  return BarChartGroupData(
                    x: entry.key,
                    barRods: [
                      BarChartRodData(
                        toY: entry.value.value,
                        color: _chartPalette[entry.key % _chartPalette.length],
                        width: 24,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
                      ),
                    ],
                    showingTooltipIndicators: const [],
                  );
                }).toList(),
              ),
              duration: Duration.zero,
            ),
          ),
          if (!hasRealData)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'Add expenses to see spending by category',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: FinwiseTheme.textSecondary(context),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPieChartCard() {
    final entries = _sortedCategoryEntries;
    final total = entries.fold<double>(0.0, (sum, entry) => sum + entry.value);
    final hasData = entries.isNotEmpty && total > 0;

    return _buildCardShell(
      title: 'Spending Distribution',
      subtitle: 'Category-wise share for $selectedPeriod',
      child: hasData
          ? Column(
              children: [
                SizedBox(
                  height: 240,
                  child: PieChart(
                    PieChartData(
                      centerSpaceRadius: 54,
                      sectionsSpace: 2,
                      sections: entries.asMap().entries.map((entry) {
                        final index = entry.key;
                        final item = entry.value;
                        final percent = (item.value / total) * 100;
                        return PieChartSectionData(
                          color: _chartPalette[index % _chartPalette.length],
                          value: item.value,
                          radius: 74,
                          title: '${percent.round()}%',
                          titleStyle: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                ...entries.take(5).toList().asMap().entries.map((entry) {
                  final index = entry.key;
                  final item = entry.value;
                  final percent = (item.value / total) * 100;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: _chartPalette[index % _chartPalette.length],
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item.key,
                            style: GoogleFonts.poppins(
                              color: FinwiseTheme.textPrimary(context),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          '${percent.toStringAsFixed(1)}%  •  ${_formatCurrency(item.value)}',
                          style: GoogleFonts.poppins(
                            color: FinwiseTheme.textSecondary(context),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            )
          : _buildEmptyState(
              'Add expenses to see category-wise spending distribution.',
            ),
    );
  }

  Widget _buildTrendCard() {
    final points = _buildTrendData();
    final hasData = points.any((point) => point.amount > 0);
    final maxY = hasData
        ? points.map((point) => point.amount).reduce((a, b) => a > b ? a : b)
        : 1.0;

    return _buildCardShell(
      title: 'Spending Trend',
      subtitle: _trendSubtitle(),
      child: hasData
          ? SizedBox(
              height: 250,
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: maxY * 1.25,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: maxY > 0 ? maxY / 4 : 1,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: FinwiseTheme.isDark(context)
                          ? Colors.white.withValues(alpha: 0.12)
                          : Colors.grey.shade200,
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        getTitlesWidget: (value, meta) => Text(
                          value >= 1000
                              ? '${(value / 1000).toStringAsFixed(0)}k'
                              : value.toStringAsFixed(0),
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            color: FinwiseTheme.textSecondary(context),
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        interval: 1,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= points.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              points[index].label,
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                color: FinwiseTheme.textPrimary(context),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => kDeepBlue,
                      getTooltipItems: (touchedSpots) {
                        return touchedSpots.map((spot) {
                          final index = spot.x.toInt();
                          if (index < 0 || index >= points.length) return null;
                          final point = points[index];
                          return LineTooltipItem(
                            '${point.label}\n${_formatCurrency(point.amount)}',
                            GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          );
                        }).toList();
                      },
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      isCurved: true,
                      color: kGraphTeal,
                      barWidth: 4,
                      isStrokeCapRound: true,
                      belowBarData: BarAreaData(
                        show: true,
                        color: kGraphTeal.withValues(alpha: 0.16),
                      ),
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, percent, barData, index) {
                          return FlDotCirclePainter(
                            radius: 4,
                            color: kTealGreen,
                            strokeWidth: 2,
                            strokeColor: Colors.white,
                          );
                        },
                      ),
                      spots: points.asMap().entries.map((entry) {
                        return FlSpot(entry.key.toDouble(), entry.value.amount);
                      }).toList(),
                    ),
                  ],
                ),
                duration: Duration.zero,
              ),
            )
          : _buildEmptyState(
              'Add expenses to see daily, weekly, and monthly spending patterns.',
            ),
    );
  }

  Widget _buildCardShell({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: FinwiseTheme.cardOnForm(context),
        borderRadius: BorderRadius.circular(35),
        boxShadow: [
          BoxShadow(
            color: FinwiseTheme.isDark(context)
                ? Colors.black.withValues(alpha: 0.35)
                : Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            spreadRadius: 5,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.bold,
              color: FinwiseTheme.textPrimary(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: FinwiseTheme.textSecondary(context),
            ),
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: FinwiseTheme.textSecondary(context),
          ),
        ),
      ),
    );
  }

  Widget _buildIncomeExpenseRow() {
    final totalIncome = _totalIncome;
    final totalExpense = _totalExpenses;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _buildBottomMiniStat(
          'Income',
          _formatCurrency(totalIncome),
          Icons.outbox,
          _incomeAmountColor(context),
        ),
        _buildBottomMiniStat(
          'Expense',
          _formatCurrency(totalExpense),
          Icons.move_to_inbox,
          _expenseAmountColor(context),
        ),
      ],
    );
  }

  Widget _buildBottomMiniStat(
    String label,
    String amount,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Icon(icon, color: color, size: 30),
        const SizedBox(height: 4),
        Text(
          label,
          style: GoogleFonts.poppins(
            color: FinwiseTheme.textSecondary(context),
            fontSize: 14,
          ),
        ),
        Text(
          amount,
          style: GoogleFonts.poppins(
            color: color,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Map<String, double> _getExpensesByCategory() {
    final filtered = _filterTransactionsByPeriod();
    final byCategory = <String, double>{};
    for (final transaction in filtered) {
      if (transaction.amount < 0) {
        byCategory[transaction.category] =
            (byCategory[transaction.category] ?? 0) + transaction.amount.abs();
      }
    }
    return byCategory;
  }

  List<MapEntry<String, double>> get _sortedCategoryEntries {
    final entries = _getExpensesByCategory().entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries;
  }

  List<TransactionEntry> _filterTransactionsByPeriod() {
    final now = DateTime.now();
    bool test(TransactionEntry transaction) {
      switch (selectedPeriod) {
        case 'Daily':
          return transaction.dateTime.year == now.year &&
              transaction.dateTime.month == now.month &&
              transaction.dateTime.day == now.day;
        case 'Weekly':
          final diff = now.difference(transaction.dateTime).inDays;
          return diff >= 0 && diff < 7;
        case 'Monthly':
          return transaction.dateTime.year == now.year &&
              transaction.dateTime.month == now.month;
        case 'Year':
          return transaction.dateTime.year == now.year;
        default:
          return true;
      }
    }

    return _transactions.where(test).toList();
  }

  List<_TrendPoint> _buildTrendData() {
    switch (selectedPeriod) {
      case 'Daily':
        return _dailyTrend();
      case 'Weekly':
        return _weeklyTrend();
      case 'Monthly':
        return _monthlyTrend();
      case 'Year':
        return _yearlyTrend();
      default:
        return _weeklyTrend();
    }
  }

  List<_TrendPoint> _dailyTrend() {
    final now = DateTime.now();
    final points = <_TrendPoint>[];
    for (var i = 6; i >= 0; i--) {
      final day = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: i));
      final total = _transactions
          .where((t) => t.amount < 0)
          .where(
            (t) =>
                t.dateTime.year == day.year &&
                t.dateTime.month == day.month &&
                t.dateTime.day == day.day,
          )
          .fold<double>(0.0, (sum, t) => sum + t.amount.abs());
      points.add(_TrendPoint(_weekdayLabel(day.weekday), total));
    }
    return points;
  }

  List<_TrendPoint> _weeklyTrend() {
    final now = DateTime.now();
    final startOfCurrentWeek = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));
    final points = <_TrendPoint>[];
    for (var i = 5; i >= 0; i--) {
      final weekStart = startOfCurrentWeek.subtract(Duration(days: i * 7));
      final weekEnd = weekStart.add(const Duration(days: 7));
      final total = _transactions
          .where((t) => t.amount < 0)
          .where(
            (t) =>
                !t.dateTime.isBefore(weekStart) && t.dateTime.isBefore(weekEnd),
          )
          .fold<double>(0.0, (sum, t) => sum + t.amount.abs());
      points.add(_TrendPoint('W${6 - i + 1}', total));
    }
    return points;
  }

  List<_TrendPoint> _monthlyTrend() {
    final now = DateTime.now();
    final points = <_TrendPoint>[];
    for (var i = 5; i >= 0; i--) {
      final monthDate = DateTime(now.year, now.month - i, 1);
      final nextMonth = DateTime(monthDate.year, monthDate.month + 1, 1);
      final total = _transactions
          .where((t) => t.amount < 0)
          .where(
            (t) =>
                !t.dateTime.isBefore(monthDate) &&
                t.dateTime.isBefore(nextMonth),
          )
          .fold<double>(0.0, (sum, t) => sum + t.amount.abs());
      points.add(_TrendPoint(_monthShort(monthDate.month), total));
    }
    return points;
  }

  List<_TrendPoint> _yearlyTrend() {
    final now = DateTime.now();
    final points = <_TrendPoint>[];
    for (var i = 4; i >= 0; i--) {
      final year = now.year - i;
      final total = _transactions
          .where((t) => t.amount < 0 && t.dateTime.year == year)
          .fold<double>(0.0, (sum, t) => sum + t.amount.abs());
      points.add(_TrendPoint(year.toString(), total));
    }
    return points;
  }

  String _trendSubtitle() {
    switch (selectedPeriod) {
      case 'Daily':
        return 'Last 7 days of spending';
      case 'Weekly':
        return 'Last 6 weeks of spending';
      case 'Monthly':
        return 'Last 6 months of spending';
      case 'Year':
        return 'Last 5 years of spending';
      default:
        return 'Spending trend';
    }
  }

  _SummaryReport _buildSummaryReport() {
    final now = DateTime.now();
    final startOfThisWeek = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));
    final startOfLastWeek = startOfThisWeek.subtract(const Duration(days: 7));
    final thisWeek = _expenseBetween(
      startOfThisWeek,
      now.add(const Duration(days: 1)),
    );
    final lastWeek = _expenseBetween(startOfLastWeek, startOfThisWeek);
    final monthlySpend = _transactions
        .where(
          (t) =>
              t.amount < 0 &&
              t.dateTime.year == now.year &&
              t.dateTime.month == now.month,
        )
        .fold<double>(0.0, (sum, t) => sum + t.amount.abs());
    final topCategory = _sortedCategoryEntries.isEmpty
        ? null
        : _sortedCategoryEntries.first;

    String headline;
    if (lastWeek == 0 && thisWeek == 0) {
      headline = 'No spending recorded yet this week.';
    } else if (lastWeek == 0) {
      headline =
          'You started tracking ${_formatCurrency(thisWeek)} in spending this week.';
    } else {
      final change = ((thisWeek - lastWeek) / lastWeek) * 100;
      final direction = change >= 0 ? 'more' : 'less';
      headline =
          'You spent ${change.abs().round()}% $direction this week than last week.';
    }

    final usageText = _monthlyIncome > 0
        ? 'That is ${((monthlySpend / _monthlyIncome) * 100).clamp(0.0, 999.0).round()}% of your monthly income.'
        : 'Set your monthly income to unlock budget health tracking.';
    final categoryText = topCategory != null
        ? 'Your highest spending category is ${topCategory.key} at ${_formatCurrency(topCategory.value)}.'
        : 'Add a few categorized expenses to reveal your top spending area.';

    return _SummaryReport(headline: headline, body: '$categoryText $usageText');
  }

  double _expenseBetween(DateTime startInclusive, DateTime endExclusive) {
    return _transactions
        .where((t) => t.amount < 0)
        .where(
          (t) =>
              !t.dateTime.isBefore(startInclusive) &&
              t.dateTime.isBefore(endExclusive),
        )
        .fold<double>(0.0, (sum, t) => sum + t.amount.abs());
  }

  double get _totalIncome => _transactions
      .where((entry) => entry.amount >= 0)
      .fold(0.0, (sum, entry) => sum + entry.amount);

  double get _totalExpenses => _transactions
      .where((entry) => entry.amount < 0)
      .fold(0.0, (sum, entry) => sum + entry.amount.abs());

  double get _balance =>
      _transactions.fold(0.0, (sum, entry) => sum + entry.amount);

  Color _incomeAmountColor(BuildContext context) =>
      FinwiseTheme.isDark(context) ? kTealGreen : kDeepBlue;

  Color _expenseAmountColor(BuildContext context) =>
      FinwiseTheme.isDark(context) ? Colors.cyanAccent : kGraphTeal;

  String _formatCurrency(double amount, {bool signed = false}) {
    final value = amount.abs().toStringAsFixed(2);
    if (signed) {
      final sign = amount < 0 ? '-' : '';
      return '$sign Rs $value';
    }
    return 'Rs $value';
  }

  String _weekdayLabel(int weekday) {
    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return labels[weekday - 1];
  }

  String _monthShort(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month - 1];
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

class _PdfPreviewScreen extends StatelessWidget {
  const _PdfPreviewScreen({required this.fileName, required this.pdfBytes});

  final String fileName;
  final Uint8List pdfBytes;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          fileName,
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
      ),
      body: PdfPreview(
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        build: (format) async => pdfBytes,
      ),
    );
  }
}

class _TrendPoint {
  const _TrendPoint(this.label, this.amount);

  final String label;
  final double amount;
}

class _SummaryReport {
  const _SummaryReport({required this.headline, required this.body});

  final String headline;
  final String body;
}
