import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/signup_screen.dart';
import 'services/auth_service.dart';
import 'services/market_advisor_service.dart';
import 'services/transaction_service.dart';
import 'services/budget_service.dart';
import 'services/theme_service.dart';
import 'services/merchant_resolver.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  final authService = AuthService();
  await authService.init();
  await TransactionService.instance.init();
  await BudgetService.instance.init();
  final themeService = ThemeService();
  await themeService.init();
  await MerchantResolver.load();
  await MarketAdvisorService.instance.startMarketFeeds();
  runApp(
    AuthScope(
      auth: authService,
      child: Finwise(authService: authService, themeService: themeService),
    ),
  );
}

class Finwise extends StatelessWidget {
  const Finwise({
    super.key,
    required this.authService,
    required this.themeService,
  });

  final AuthService authService;
  final ThemeService themeService;

  static ThemeData _lightTheme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF191A4C),
        brightness: Brightness.light,
      ),
      splashColor: Colors.white24,
      highlightColor: Colors.transparent,
    );
    return base.copyWith(
      textTheme: GoogleFonts.poppinsTextTheme(base.textTheme),
    );
  }

  static ThemeData _darkTheme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF00D09E),
        brightness: Brightness.dark,
      ),
      splashColor: Colors.white12,
      highlightColor: Colors.transparent,
    );
    final textTheme = GoogleFonts.poppinsTextTheme(base.textTheme).apply(
      bodyColor: const Color(0xFFF7F8FF),
      displayColor: const Color(0xFFF7F8FF),
    );
    return base.copyWith(
      scaffoldBackgroundColor: const Color(0xFF0E1320),
      canvasColor: const Color(0xFF171A2B),
      cardColor: const Color(0xFF23273A),
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      listTileTheme: const ListTileThemeData(
        textColor: Color(0xFFF7F8FF),
        iconColor: Color(0xFFD3D8EA),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        labelStyle: TextStyle(color: Color(0xFFD3D8EA)),
        hintStyle: TextStyle(color: Color(0xFFAEB7CF)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthService>.value(value: authService),
        ChangeNotifierProvider<ThemeService>.value(value: themeService),
      ],
      child: Consumer<ThemeService>(
        builder: (context, theme, _) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _lightTheme(),
            darkTheme: _darkTheme(),
            themeMode: theme.themeMode,
            home: SplashScreen(authService: authService),
            routes: {
              '/login': (context) => const LoginScreen(),
              '/signup': (context) => const SignUpScreen(),
            },
          );
        },
      ),
    );
  }
}
