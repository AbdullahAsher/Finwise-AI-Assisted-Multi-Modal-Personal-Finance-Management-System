import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/finwise_theme.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../services/biometric_auth_service.dart';
import '../services/fingerprint_login_service.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SecurityFingerprintScreen extends StatefulWidget {
  const SecurityFingerprintScreen({super.key});

  @override
  State<SecurityFingerprintScreen> createState() => _SecurityFingerprintScreenState();
}

class _SecurityFingerprintScreenState extends State<SecurityFingerprintScreen> with TickerProviderStateMixin {
  
  // Consistency Palette
  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);
  static const kFormBg = Color(0xFFF3F2FF);
  static const kInputBg = Color(0xFF53558A);
  static const kLabelColor = Color(0xFF093030);

  bool _isAuthenticating = false;
  final TextEditingController _passwordController = TextEditingController();

  /// Google-only Firebase users have no password; we re-auth with Google instead.
  late final bool _verifyWithGoogle;

  @override
  void initState() {
    super.initState();
    final u = FirebaseAuth.instance.currentUser;
    _verifyWithGoogle = u != null && !_userHasPasswordProvider(u);
  }

  static bool _userHasPasswordProvider(User user) {
    return user.providerData.any((p) => p.providerId == 'password');
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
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

          // Decorative background bubbles
          _buildAnimatedBubble(left: -329, top: -446, size: 700, 
              colors: [const Color(0xFF191A4C), const Color(0xFF2A2B7F), const Color(0xFF3A3CB2)]),
          _buildAnimatedBubble(left: -225, top: -342, size: 492, 
              colors: [const Color(0xFF9599D3), const Color(0xFF6C71B3), const Color(0xFF444993)]),

          // Main content
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.maybePop(context),
                        child: const Icon(Icons.arrow_back, color: Colors.white, size: 24),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _fadeIn(
                  delay: 0,
                  child: Text(
                    'Security Fingerprint',
                    style: GoogleFonts.poppins(
                      fontSize: 28, // Slightly smaller to fit long title
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 50),
                
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: FinwiseTheme.formBg(context),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(70),
                        topRight: Radius.circular(70),
                      ),
                    ),
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 35, vertical: 60),
                      child: Column(
                        children: [
                            // Large Fingerprint Illustration Circle
                            _buildFingerprintHero(),
                            
                            const SizedBox(height: 40),
                            
                            Text(
                              "Enable Fingerprint Login",
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: FinwiseTheme.textPrimary(context),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _verifyWithGoogle
                                  ? "Confirm it’s you with Google, then use your fingerprint to enable quick sign-in."
                                  : "Enter your password to enable fingerprint sign-in.",
                              style: GoogleFonts.leagueSpartan(
                                fontSize: 14,
                                color: FinwiseTheme.textSecondary(context),
                              ),
                            ),
                            
                            const SizedBox(height: 35),

                            if (!_verifyWithGoogle)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                                decoration: BoxDecoration(
                                  color: kInputBg.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: kInputBg.withOpacity(0.25)),
                                ),
                                child: TextField(
                                  controller: _passwordController,
                                  obscureText: true,
                                  style: GoogleFonts.poppins(color: FinwiseTheme.textPrimary(context), fontSize: 15),
                                  decoration: InputDecoration(
                                    labelText: 'Account Password',
                                    labelStyle: GoogleFonts.poppins(color: FinwiseTheme.textSecondary(context), fontSize: 12),
                                    border: InputBorder.none,
                                    suffixIcon: Icon(Icons.lock_outline_rounded, color: FinwiseTheme.textSecondary(context)),
                                  ),
                                ),
                              ),

                            if (!_verifyWithGoogle) const SizedBox(height: 20),

                            _buildMainButton(
                              text: _isAuthenticating ? "Enabling..." : "Enable Fingerprint",
                              color: kInputBg,
                              textColor: Colors.white,
                              onPressed: _enableFingerprintLogin,
                            ),
                        ],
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

  // UNIQUE WIDGETS FOR THIS SCREEN

  Widget _buildFingerprintHero() {
    return Container(
      width: 180,
      height: 180,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 20,
            spreadRadius: 5,
          )
        ],
      ),
      child: Center(
        child: Icon(
          Icons.fingerprint_rounded,
          size: 100,
          color: kLabelColor.withOpacity(0.8),
        ),
      ),
    );
  }

  Future<void> _enableFingerprintLogin() async {
    if (_isAuthenticating) return;
    HapticFeedback.heavyImpact();

    if (_verifyWithGoogle) {
      await _enableFingerprintWithGoogle();
      return;
    }

    final password = _passwordController.text.trim();
    if (password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your account password.')),
      );
      return;
    }

    setState(() => _isAuthenticating = true);

    final firebaseUser = FirebaseAuth.instance.currentUser;
    final email = firebaseUser?.email;
    if (firebaseUser == null || email == null || email.isEmpty) {
      setState(() => _isAuthenticating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No logged-in user found.')),
      );
      return;
    }

    // Step 1: verify password with Firebase (reauth)
    try {
      final credential = EmailAuthProvider.credential(email: email, password: password);
      await firebaseUser.reauthenticateWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _isAuthenticating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Password verification failed: ${e.message ?? e.code}')),
      );
      return;
    } catch (e) {
      if (!mounted) return;
      setState(() => _isAuthenticating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Password verification failed. (${e.runtimeType})')),
      );
      return;
    }

    await _promptBiometricAndStore(
      email: email,
      password: password,
      useGoogle: false,
    );
  }

  Future<void> _enableFingerprintWithGoogle() async {
    setState(() => _isAuthenticating = true);

    final firebaseUser = FirebaseAuth.instance.currentUser;
    final email = firebaseUser?.email;
    if (firebaseUser == null || email == null || email.isEmpty) {
      setState(() => _isAuthenticating = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No logged-in user found.')),
        );
      }
      return;
    }

    final authService = AuthScope.of(context);
    try {
      await authService.reauthenticateWithGoogle();
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _isAuthenticating = false);
      if (e.code == 'google-sign-in-canceled') {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Google verification failed: ${e.message ?? e.code}')),
      );
      return;
    } catch (e) {
      if (!mounted) return;
      setState(() => _isAuthenticating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Google verification failed. (${e.runtimeType})')),
      );
      return;
    }

    await _promptBiometricAndStore(
      email: email,
      password: null,
      useGoogle: true,
    );
  }

  Future<void> _promptBiometricAndStore({
    required String email,
    required String? password,
    required bool useGoogle,
  }) async {
    final can = await BiometricAuthService.instance.canAuthenticate();
    if (!mounted) return;
    if (!can) {
      setState(() => _isAuthenticating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No fingerprint biometric available on this device.')),
      );
      return;
    }

    bool ok;
    try {
      ok = await BiometricAuthService.instance.authenticate(
        localizedReason: 'Verify with fingerprint to enable fingerprint login.',
      );
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() => _isAuthenticating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Fingerprint error: ${e.toString()}')),
      );
      return;
    }
    if (!mounted) return;

    setState(() => _isAuthenticating = false);
    if (ok) {
      if (useGoogle) {
        await FingerprintLoginService.instance.enableGoogle(email: email);
      } else if (password != null) {
        await FingerprintLoginService.instance.enable(email: email, password: password);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fingerprint login enabled successfully.')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fingerprint authentication failed or canceled.')),
      );
    }
  }

  // CORE REUSABLE WIDGETS

  Widget _buildMainButton({required String text, required Color color, required Color textColor, required VoidCallback onPressed}) {
    return Container(
      height: 55,
      width: 280,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: textColor,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        ),
        child: Text(text, style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _fadeIn({required Widget child, int delay = 0, double slideOffset = 30}) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutQuart,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, slideOffset * (1 - value)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  Widget _buildAnimatedBubble({required double left, required double top, required double size, required List<Color> colors}) {
    return Positioned(
      left: left,
      top: top,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.8, end: 1.0),
        duration: const Duration(seconds: 2),
        curve: Curves.elasticOut,
        builder: (context, value, child) => Transform.scale(scale: value, child: child),
        child: Opacity(
          opacity: 0.50,
          child: Container(
            width: size, height: size,
            decoration: ShapeDecoration(
              gradient: LinearGradient(colors: colors),
              shape: const OvalBorder(),
            ),
          ),
        ),
      ),
    );
  }
}
