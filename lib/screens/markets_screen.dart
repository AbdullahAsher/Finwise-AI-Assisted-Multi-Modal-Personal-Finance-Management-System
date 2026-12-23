import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../services/market_advisor_service.dart';
import '../theme/finwise_theme.dart';
import 'custom_chatbot_fab.dart';
import 'custom_nav_bar.dart';
import 'dashboard_screen.dart';
import 'insights_screen.dart';
import 'profile_home_screen.dart';

class MarketsScreen extends StatefulWidget {
  const MarketsScreen({super.key});

  @override
  State<MarketsScreen> createState() => _MarketsScreenState();
}

class _MarketsScreenState extends State<MarketsScreen> {
  static const kDeepBlue = Color(0xFF191A4C);
  static const kAccentPurple = Color(0xFF5E5F92);
  static const kTealGreen = Color(0xFF00D09E);

  StreamSubscription<MarketAdvisorSnapshot>? _subscription;
  MarketAdvisorSnapshot? _snapshot;
  bool _loading = true;
  bool _refreshing = false;
  bool _disclaimerPromptShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _start();
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    final email = AuthScope.of(context).currentUser?.email;
    if (email == null || email.isEmpty) {
      if (!mounted) return;
      setState(() => _loading = false);
      return;
    }

    _subscription = MarketAdvisorService.instance.watch(email).listen((
      snapshot,
    ) {
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _loading = false;
      });
      _showDisclaimerIfNeeded(email, snapshot);
    });

    final current = await MarketAdvisorService.instance.currentSnapshot();
    if (!mounted) return;
    setState(() {
      _snapshot = current;
      _loading = false;
    });
    _showDisclaimerIfNeeded(email, current);
  }

  void _showDisclaimerIfNeeded(String email, MarketAdvisorSnapshot snapshot) {
    if (_disclaimerPromptShown || snapshot.disclaimerAcceptedAt != null) return;
    _disclaimerPromptShown = true;
    showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 30),
          decoration: BoxDecoration(
            color: FinwiseTheme.cardOnForm(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Investment Disclaimer',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: FinwiseTheme.textPrimary(context),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                MarketAdvisorService.disclaimerText,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  height: 1.5,
                  color: FinwiseTheme.textSecondary(context),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    await MarketAdvisorService.instance.acceptDisclaimer(email);
                    if (context.mounted) {
                      Navigator.pop(context);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kDeepBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text('I Understand'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _refreshAnalysis() async {
    setState(() => _refreshing = true);
    try {
      await MarketAdvisorService.instance
          .refreshAnalysis(force: true)
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      final snapshot = await MarketAdvisorService.instance
          .currentSnapshot()
          .timeout(const Duration(seconds: 5));
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
      });
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Refresh timed out. Showing the latest saved analysis instead.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not refresh analysis: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _refreshing = false);
      }
    }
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
          _buildAnimatedBubble(left: -329, top: -446, size: 700),
          _buildAnimatedBubble(left: -225, top: -342, size: 492),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildAppBar(),
                _buildHeroHeader(),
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
                    child: _loading
                        ? const Center(child: CircularProgressIndicator())
                        : ListView(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(24, 28, 24, 120),
                            children: [
                              _buildActionsRow(),
                              const SizedBox(height: 18),
                              if (_snapshot != null &&
                                  _snapshot!.usingFallbackData)
                                _buildFallbackBanner(),
                              if (_snapshot != null)
                                ..._snapshot!.cards.map(_buildInstrumentCard),
                            ],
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
            'Live Markets',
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

  Widget _buildHeroHeader() {
    final card = _snapshot?.cards.isNotEmpty == true
        ? _snapshot!.cards.first
        : null;
    final savings = card?.totalSavings ?? 0.0;
    final suggestion = card?.investmentAdvice.maxInvestAmount ?? 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Savings-linked market advisor',
              style: GoogleFonts.poppins(
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Total savings: Rs ${savings.toStringAsFixed(2)}',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Suggested max investment: Rs ${suggestion.toStringAsFixed(2)}',
              style: GoogleFonts.poppins(color: Colors.white, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionsRow() {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _refreshing ? null : _refreshAnalysis,
            icon: _refreshing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
            label: Text(_refreshing ? 'Refreshing...' : 'Refresh Analysis'),
            style: ElevatedButton.styleFrom(
              backgroundColor: kDeepBlue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const InsightsScreen()),
              );
            },
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Calculators'),
            style: OutlinedButton.styleFrom(
              foregroundColor: FinwiseTheme.textPrimary(context),
              side: BorderSide(color: FinwiseTheme.textSecondary(context)),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFallbackBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4D6),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        'Live API keys are not configured or temporarily unavailable, so demo market data is being shown while AI ranges and savings advice continue to work.',
        style: GoogleFonts.poppins(
          fontSize: 12,
          height: 1.5,
          color: const Color(0xFF6A5500),
        ),
      ),
    );
  }

  Widget _buildInstrumentCard(MarketInstrumentCardData card) {
    final signalColor = Color(card.signalColorHex);
    final signalTitle = switch (card.signal) {
      'BUY' => 'Buy Zone',
      'SELL' => 'Sell Zone',
      _ => 'Watching',
    };
    final adviceHeadline = switch (card.signal) {
      'BUY' =>
        'If price is in the buy zone, consider investing up to Rs ${card.investmentAdvice.maxInvestAmount.toStringAsFixed(2)}.',
      'SELL' =>
        'Price is in the sell zone. Review your position before making any move.',
      _ =>
        'If price enters the buy zone, consider investing up to Rs ${card.investmentAdvice.maxInvestAmount.toStringAsFixed(2)} (${card.investmentAdvice.percentage.toStringAsFixed(0)}% of your savings).',
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: FinwiseTheme.cardOnForm(context),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: signalColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  card.isUp
                      ? Icons.north_east_rounded
                      : Icons.south_east_rounded,
                  color: signalColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      card.label,
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: FinwiseTheme.textPrimary(context),
                      ),
                    ),
                    Text(
                      '${card.displayPair} • ${card.dataSourceLabel}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: FinwiseTheme.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: signalColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  signalTitle,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: signalColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _metricTile(
                  'Live price',
                  _formatPrice(card.currentPrice),
                  card.isUp ? kTealGreen : const Color(0xFFE14D2A),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _metricTile(
                  '24h high / low',
                  '${_formatPrice(card.dayHigh)} / ${_formatPrice(card.dayLow)}',
                  FinwiseTheme.textPrimary(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _rangeRow(
            'Buy zone',
            card.range.buyLow,
            card.range.buyHigh,
            const Color(0xFF00A86B),
          ),
          const SizedBox(height: 10),
          _rangeRow(
            'Sell zone',
            card.range.sellLow,
            card.range.sellHigh,
            const Color(0xFFE14D2A),
          ),
          const SizedBox(height: 14),
          Text(
            card.signalMessage,
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: signalColor,
            ),
          ),
          if (card.signal == 'BUY') ...[
            const SizedBox(height: 6),
            Text(
              'Current price: ${_formatPrice(card.currentPrice)}',
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: FinwiseTheme.textPrimary(context),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F8FF),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              '$adviceHeadline\n${card.investmentAdvice.message}',
              style: GoogleFonts.poppins(
                fontSize: 13,
                height: 1.5,
                color: const Color(0xFF183153),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Ranges last updated: ${_timeAgo(card.rangesGeneratedAt)}',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: FinwiseTheme.textSecondary(context),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            card.disclaimer,
            style: GoogleFonts.poppins(
              fontSize: 11,
              height: 1.5,
              color: FinwiseTheme.textSecondary(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricTile(String label, String value, Color valueColor) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: FinwiseTheme.isDark(context)
            ? const Color(0xFF1E2337)
            : const Color(0xFFF7F8FC),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: FinwiseTheme.textSecondary(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _rangeRow(String label, double low, double high, Color accent) {
    return Row(
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: FinwiseTheme.textPrimary(context),
            ),
          ),
        ),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              '${_formatPrice(low)} - ${_formatPrice(high)}',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: accent,
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _formatPrice(double value) {
    if (value >= 100) {
      return 'Rs ${value.toStringAsFixed(2)}';
    }
    return value.toStringAsFixed(4);
  }

  String _timeAgo(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes} min ago';
    if (diff.inDays < 1) return '${diff.inHours} hr ago';
    return '${diff.inDays} day ago';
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
        builder: (context, value, child) => Transform.scale(
          scale: value,
          alignment: Alignment.center,
          child: child,
        ),
        child: Opacity(
          opacity: 0.55,
          child: Container(
            width: size,
            height: size,
            decoration: const ShapeDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF191A4C),
                  Color(0xFF2A2B7F),
                  Color(0xFF00D09E),
                ],
              ),
              shape: OvalBorder(),
            ),
          ),
        ),
      ),
    );
  }
}
