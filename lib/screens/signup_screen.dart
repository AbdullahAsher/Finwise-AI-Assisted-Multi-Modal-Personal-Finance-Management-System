import 'dart:ui';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../theme/finwise_theme.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'dashboard_screen.dart';
import '../services/auth_service.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen>
    with TickerProviderStateMixin {
  bool _isObscured = true;
  bool _isConfirmObscured = true;

  // Controllers for validation
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  String? _errorText;

  // Validation States
  bool hasUppercase = false;
  bool hasDigits = false;
  bool hasSpecialCharacters = false;
  bool hasMinLength = false;

  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);
  static const kInputBg = Color(0xFF53558A);
  static const kTealAccent = Color(0xFF3EC4BE);

  @override
  void initState() {
    super.initState();
    // Listen to password changes
    _passController.addListener(_validatePassword);
  }

  void _validatePassword() {
    final password = _passController.text;
    setState(() {
      hasUppercase = password.contains(RegExp(r'[A-Z]'));
      hasDigits = password.contains(RegExp(r'[0-9]'));
      hasSpecialCharacters = password.contains(
        RegExp(r'[!@#$%^&*(),.?":{}|<>]'),
      );
      hasMinLength = password.length >= 8;
    });
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
            colors: [
              const Color(0xFF191A4C),
              const Color(0xFF2A2B7F),
              const Color(0xFF3A3CB2),
            ],
          ),
          _buildAnimatedBubble(
            left: -225,
            top: -342,
            size: 492,
            colors: [
              const Color(0xFF9599D3),
              const Color(0xFF6C71B3),
              const Color(0xFF444993),
            ],
          ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                const SizedBox(height: 20),
                _fadeIn(
                  delay: 0,
                  child: Text(
                    'Create Account',
                    style: GoogleFonts.poppins(
                      fontSize: 32,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                const SizedBox(height: 30),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 35,
                        vertical: 40,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel(context, "Full Name"),
                          _buildGlassTextField(
                            hint: "John Doe",
                            controller: _fullNameController,
                          ),
                          const SizedBox(height: 20),

                          _buildLabel(context, "Email"),
                          _buildGlassTextField(
                            hint: "example@example.com",
                            controller: _emailController,
                          ),
                          const SizedBox(height: 20),

                          _buildLabel(context, "Password"),
                          _buildGlassTextField(
                            hint: "Enter Password",
                            isPassword: true,
                            controller: _passController, // Attached controller
                            obscureText: _isObscured,
                            toggleVisibility: () {
                              HapticFeedback.selectionClick();
                              setState(() => _isObscured = !_isObscured);
                            },
                          ),

                          // PASSWORD VALIDATION RULES
                          const SizedBox(height: 12),
                          _buildValidationRow(
                            context,
                            "Minimum 8 characters",
                            hasMinLength,
                          ),
                          _buildValidationRow(
                            context,
                            "At least 1 uppercase letter",
                            hasUppercase,
                          ),
                          _buildValidationRow(
                            context,
                            "At least 1 number",
                            hasDigits,
                          ),
                          _buildValidationRow(
                            context,
                            "At least 1 special symbol",
                            hasSpecialCharacters,
                          ),

                          const SizedBox(height: 25),

                          _buildLabel(context, "Confirm Password"),
                          _buildGlassTextField(
                            hint: "Confirm Password",
                            isPassword: true,
                            controller: _confirmController,
                            obscureText: _isConfirmObscured,
                            toggleVisibility: () {
                              HapticFeedback.selectionClick();
                              setState(
                                () => _isConfirmObscured = !_isConfirmObscured,
                              );
                            },
                          ),
                          if (_errorText != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              _errorText!,
                              style: GoogleFonts.poppins(
                                color: Colors.redAccent,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                          const SizedBox(height: 30),

                          _buildMainButton(
                            text: "Sign Up",
                            color: Colors.white,
                            textColor: kDeepBlue,
                            onPressed: () async {
                              final fullName = _fullNameController.text.trim();
                              final email = _emailController.text.trim();
                              final password = _passController.text;
                              final confirmPassword = _confirmController.text;

                              if (fullName.isEmpty || email.isEmpty) {
                                setState(() {
                                  _errorText =
                                      'Please complete all required fields.';
                                });
                                return;
                              }

                              if (!email.contains('@')) {
                                setState(() {
                                  _errorText =
                                      'Please enter a valid email address.';
                                });
                                return;
                              }

                              if (!AuthService.isAllowedEmailDomain(email)) {
                                setState(() {
                                  _errorText =
                                      AuthService.allowedDomainMessage();
                                });
                                return;
                              }

                              if (!hasUppercase ||
                                  !hasDigits ||
                                  !hasSpecialCharacters ||
                                  !hasMinLength) {
                                setState(() {
                                  _errorText =
                                      'Please meet all password requirements.';
                                });
                                return;
                              }

                              if (password != confirmPassword) {
                                setState(() {
                                  _errorText = 'Passwords do not match.';
                                });
                                return;
                              }

                              try {
                                final auth = AuthScope.of(context);
                                final saved = await auth.signUp(
                                  fullName: fullName,
                                  email: email,
                                  password: password,
                                );

                                if (!mounted) return;

                                if (saved) {
                                  setState(() => _errorText = null);
                                  Navigator.pushAndRemoveUntil(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const DashboardScreen(),
                                    ),
                                    (route) => false,
                                  );
                                } else {
                                  setState(() {
                                    _errorText =
                                        'Unable to create account. Try again.';
                                  });
                                }
                              } on FirebaseAuthException catch (e) {
                                if (!mounted) return;
                                setState(() {
                                  _errorText = _getAuthErrorMessage(e.code);
                                });
                              }
                            },
                          ),

                          const SizedBox(height: 20),
                          Center(
                            child: GestureDetector(
                              onTap: () => Navigator.maybePop(context),
                              child: RichText(
                                text: TextSpan(
                                  style: GoogleFonts.leagueSpartan(
                                    color: FinwiseTheme.textSecondary(context),
                                    fontSize: 14,
                                  ),
                                  children: [
                                    const TextSpan(
                                      text: "Already have an account? ",
                                    ),
                                    TextSpan(
                                      text: "Log In",
                                      style: GoogleFonts.leagueSpartan(
                                        color: kTealGreen,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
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

  // Helper Widget for validation indicators
  Widget _buildValidationRow(BuildContext context, String text, bool isValid) {
    final muted = FinwiseTheme.textSecondary(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4, left: 15),
      child: Row(
        children: [
          Icon(
            isValid ? Icons.check_circle : Icons.circle,
            size: 14,
            color: isValid ? kTealGreen : muted.withValues(alpha: 0.55),
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: isValid ? kTealGreen : muted,
              fontWeight: isValid ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Color _inputFillColor(BuildContext context) {
    if (FinwiseTheme.isDark(context)) {
      return FinwiseTheme.cardOnForm(context);
    }
    return kInputBg.withValues(alpha: 0.85);
  }

  Color _inputTextColor(BuildContext context) {
    return FinwiseTheme.isDark(context)
        ? FinwiseTheme.textPrimary(context)
        : Colors.white;
  }

  Color _inputHintColor(BuildContext context) {
    if (FinwiseTheme.isDark(context)) {
      return FinwiseTheme.textSecondary(context).withValues(alpha: 0.8);
    }
    return Colors.white.withValues(alpha: 0.4);
  }

  Color _inputBorderColor(BuildContext context) {
    if (FinwiseTheme.isDark(context)) {
      return Colors.white.withValues(alpha: 0.08);
    }
    return Colors.white.withValues(alpha: 0.1);
  }

  Widget _buildGlassTextField({
    required String hint,
    bool isPassword = false,
    bool obscureText = false,
    VoidCallback? toggleVisibility,
    TextEditingController? controller,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: Container(
          decoration: BoxDecoration(
            color: _inputFillColor(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _inputBorderColor(context)),
          ),
          child: TextField(
            controller: controller,
            obscureText: obscureText,
            cursorColor: kTealAccent,
            style: TextStyle(color: _inputTextColor(context)),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: _inputHintColor(context)),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 15,
              ),
              suffixIcon: isPassword
                  ? IconButton(
                      icon: Icon(
                        obscureText ? Icons.visibility_off : Icons.visibility,
                        color: _inputHintColor(context),
                      ),
                      onPressed: toggleVisibility,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  String _getAuthErrorMessage(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'unauthorized-domain':
        return AuthService.allowedDomainMessage();
      case 'weak-password':
        return 'Password is too weak. Please use a stronger password.';
      case 'operation-not-allowed':
        return 'Email/password accounts are not enabled.';
      default:
        return 'Sign up failed. Please try again.';
    }
  }

  // REST OF YOUR UI WIDGETS
  Widget _buildLabel(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(left: 15, bottom: 8),
    child: Text(
      text,
      style: GoogleFonts.poppins(
        color: FinwiseTheme.textPrimary(context),
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
    ),
  );

  Widget _buildMainButton({
    required String text,
    required Color color,
    required Color textColor,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: 55,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: textColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
        child: Text(
          text,
          style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _fadeIn({
    required Widget child,
    int delay = 0,
    double slideOffset = 30,
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 800),
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, slideOffset * (1 - value)),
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
    required List<Color> colors,
  }) {
    return Positioned(
      left: left,
      top: top,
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
    );
  }
}
