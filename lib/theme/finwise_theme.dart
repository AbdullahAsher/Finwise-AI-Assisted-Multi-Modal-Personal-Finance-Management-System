import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/theme_service.dart';

/// Theme-aware palette for screens that use custom gradients/cards.
abstract final class FinwiseTheme {
  /// Uses [ThemeService] so appearance matches Settings (light / dark / system), not only Material [Theme] defaults.
  /// Subscribes to [ThemeService] so widgets calling this rebuild when the user changes appearance.
  static bool isDark(BuildContext context) {
    ThemeService svc;
    try {
      svc = Provider.of<ThemeService>(context);
    } catch (_) {
      return Theme.of(context).brightness == Brightness.dark;
    }
    switch (svc.themeMode) {
      case ThemeMode.dark:
        return true;
      case ThemeMode.light:
        return false;
      case ThemeMode.system:
        return MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    }
  }

  static Color formBg(BuildContext context) =>
      isDark(context) ? const Color(0xFF171A2B) : const Color(0xFFF3F2FF);

  static Color textPrimary(BuildContext context) =>
      isDark(context) ? const Color(0xFFF7F8FF) : const Color(0xFF052224);

  static Color textSecondary(BuildContext context) =>
      isDark(context) ? const Color(0xFFD3D8EA) : Colors.black54;

  static Color cardOnForm(BuildContext context) =>
      isDark(context) ? const Color(0xFF23273A) : Colors.white;

  static List<Color> gradientColors(BuildContext context) => isDark(context)
      ? const [Color(0xFF0A0A18), Color(0xFF122825), Color(0xFF1A3D38)]
      : const [Color(0xFF191A4C), Color(0xFF00D09E)];
}
