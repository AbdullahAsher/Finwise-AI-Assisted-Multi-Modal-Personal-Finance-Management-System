import 'dart:ui';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../theme/finwise_theme.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'signup_screen.dart';
import 'security_fingerprint_screen.dart';
import '../services/auth_service.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> with TickerProviderStateMixin {
  final TextEditingController _emailController = TextEditingController();
  String? _errorText;
  String? _successMessage;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);
  static const kFormBg = Color(0xFFF3F2FF);
  static const kInputBg = Color(0xFF53558A);
  static const kTealAccent = Color(0xFF3EC4BE);
  static const kLabelColor = Color(0xFF093030);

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
                const SizedBox(height: 40),
                _fadeIn(
                  delay: 0,
                  child: Text(
                    'Forgot Password',
                    style: GoogleFonts.poppins(
                      fontSize: 32,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      letterSpacing: 1.2,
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Text(
                              "Reset Password?",
                              style: GoogleFonts.poppins(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: FinwiseTheme.textPrimary(context),
                              ),
                            ),
                            const SizedBox(height: 40),
                            
                            _buildLabel("Enter Email Address"),
                            _buildWhiteTextField(
                              hint: "example@example.com",
                              controller: _emailController,
                            ),
                            if (_errorText != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                _errorText!,
                                style: GoogleFonts.poppins(
                                  color: Colors.redAccent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                            if (_successMessage != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                _successMessage!,
                                style: GoogleFonts.poppins(
                                  color: kTealGreen,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                            const SizedBox(height: 50),
                            _buildMainButton(
                              text: _isLoading ? "Sending..." : "Send Reset Link",
                              color: Colors.white,
                              textColor: kLabelColor,
                              onPressed: _isLoading ? () {} : () async {
                                final email = _emailController.text.trim();
                                if (email.isEmpty || !email.contains('@')) {
                                  setState(() {
                                    _errorText = 'Please enter a valid email address.';
                                    _successMessage = null;
                                  });
                                  return;
                                }
                                setState(() {
                                  _isLoading = true;
                                  _errorText = null;
                                  _successMessage = null;
                                });
                                try {
                                  final auth = AuthScope.of(context);
                                  await auth.sendPasswordResetEmail(email);
                                  if (!mounted) return;
                                  setState(() {
                                    _successMessage = 'Check your email for the password reset link.';
                                    _isLoading = false;
                                  });
                                } on FirebaseAuthException catch (e) {
                                  if (!mounted) return;
                                  setState(() {
                                    _errorText = e.code == 'user-not-found'
                                        ? 'No account found with this email.'
                                        : 'Failed to send reset email. Try again.';
                                    _isLoading = false;
                                  });
                                }
                              },
                            ),
                            
                            const SizedBox(height: 60),

                            // BIOMETRIC SECTION
                            Center(
                              child: Column(
                                children: [
                                  _biometricLink(
                                    text: "Or use fingerprint?", 
                                    icon: Icons.fingerprint_rounded,
                                    onTap: () {
                                      HapticFeedback.mediumImpact();
                                      Navigator.push(context, MaterialPageRoute(builder: (context) => const SecurityFingerprintScreen()));
                                    }
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 60),

                            _buildMainButton(
                              text: "Sign Up",
                              color: kInputBg,
                              textColor: Colors.white,
                              onPressed: () {
                                Navigator.push(context, MaterialPageRoute(builder: (context) => const SignUpScreen()));
                              },
                            ),
                            
                            const SizedBox(height: 30),
                            Center(
                              child: GestureDetector(
                                onTap: () => Navigator.maybePop(context),
                                child: RichText(
                                  text: TextSpan(
                                    style: GoogleFonts.leagueSpartan(
                                      color: kLabelColor,
                                      fontSize: 14,
                                    ),
                                    children: const [
                                      TextSpan(text: "Don't have an account? "),
                                      TextSpan(
                                        text: "Sign Up",
                                        style: TextStyle(
                                          color: kTealAccent,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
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

  // REPLACED SOCIAL ICONS WITH BIOMETRIC WIDGET
  Widget _biometricLink({required String text, required IconData icon, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: kLabelColor.withOpacity(0.7), size: 22),
          const SizedBox(width: 8),
          Text(
            text,
            style: GoogleFonts.leagueSpartan(
              color: kLabelColor,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // REMAINING CUSTOM WIDGETS (Unchanged for consistency)

  Widget _buildWhiteTextField({required String hint, TextEditingController? controller}) {
    return Container(
      decoration: BoxDecoration(
        color: FinwiseTheme.cardOnForm(context),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: FinwiseTheme.isDark(context) ? Colors.black.withOpacity(0.35) : Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.emailAddress,
        cursorColor: kTealAccent,
        style: TextStyle(color: FinwiseTheme.textPrimary(context)),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: FinwiseTheme.textPrimary(context).withOpacity(0.3)),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 25, vertical: 18),
        ),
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

  Widget _buildMainButton({required String text, required Color color, required Color textColor, required VoidCallback onPressed}) {
    return Center(
      child: Container(
        height: 55,
        width: 220,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: ElevatedButton(
          onPressed: () {
            HapticFeedback.lightImpact();
            onPressed();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: textColor,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
          ),
          child: Text(text, style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, bottom: 10),
      child: Text(text, style: GoogleFonts.poppins(color: FinwiseTheme.textPrimary(context), fontSize: 15, fontWeight: FontWeight.w600)),
    );
  }
}