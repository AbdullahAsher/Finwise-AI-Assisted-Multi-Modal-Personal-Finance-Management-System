import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dashboard_screen.dart';
import 'analysis_screen.dart';
import 'transaction_screen.dart';
import 'categories_screen.dart';
import 'markets_screen.dart';

class CustomBottomNavBar extends StatelessWidget {
  final int selectedIndex;
  final Function(int)? onTap;

  const CustomBottomNavBar({
    super.key,
    required this.selectedIndex,
    this.onTap,
  });

  void _handleNavigation(BuildContext context, int index) {
    if (index == selectedIndex) return;

    HapticFeedback.lightImpact();

    Widget targetScreen;
    switch (index) {
      case 0:
        targetScreen = const DashboardScreen();
        break;
      case 1:
        targetScreen = const AnalysisScreen();
        break;
      case 2:
        targetScreen = const TransactionScreen();
        break;
      case 3:
        targetScreen = const CategoriesScreen();
        break;
      case 4:
        targetScreen = const MarketsScreen();
        break;
      default:
        return;
    }

    // Use pushReplacement for fast, clean navigation without stack buildup
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => targetScreen,
        transitionDuration: const Duration(milliseconds: 200),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 25),
      height: 75,
      decoration: BoxDecoration(
        color: const Color(0xFF9599D4),
        borderRadius: BorderRadius.circular(40),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(40),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildNavItem(context, Icons.home_outlined, 0),
            _buildNavItem(context, Icons.analytics_outlined, 1),
            _buildNavItem(context, Icons.compare_arrows_rounded, 2),
            _buildNavItem(context, Icons.layers_outlined, 3),
            _buildNavItem(context, Icons.candlestick_chart_rounded, 4),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(BuildContext context, IconData icon, int index) {
    final isSelected = index == selectedIndex;

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          splashColor: Colors.white.withValues(alpha: 0.3),
          highlightColor: Colors.white.withValues(alpha: 0.1),
          onTap: () {
            if (onTap != null) {
              onTap!(index);
            } else {
              _handleNavigation(context, index);
            }
          },
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: isSelected
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.7),
                size: isSelected ? 32 : 30,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
