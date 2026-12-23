import 'dart:ui';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/finwise_theme.dart';
import 'forgot_password_screen.dart';
import 'dashboard_screen.dart';
import '../services/auth_service.dart';
import '../services/biometric_auth_service.dart';
import '../services/fingerprint_login_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  bool _isObscured = true;
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  String? _errorText;

  bool _isFingerprintEnabled = false;
  bool _isBiometricAvailable = false;
  bool _fingerprintBusy = false;
  bool _googleBusy = false;

  static const kInputBg = Color(0xFF53558A);

  static const kPrimaryPurple = Color(0xFF5345C0);

  static const kTealAccent = Color(0xFF3EC4BE);

  @override
  void initState() {
    super.initState();
    _loadFingerprintState();
  }

  Future<void> _loadFingerprintState() async {
    final canBiometrics = await BiometricAuthService.instance.canAuthenticate();
    final enabled = await FingerprintLoginService.instance.isEnabled();
    if (!mounted) return;
    setState(() {
      _isBiometricAvailable = canBiometrics;
      _isFingerprintEnabled = enabled;
    });
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 1. BASE GRADIENT
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: FinwiseTheme.gradientColors(context),
              ),
            ),
          ),

          // 2. THE BUBBLES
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

          // 3. MAIN CONTENT
          SafeArea(
            bottom: false,

            child: Column(
              children: [
                const SizedBox(height: 40),

                _fadeIn(
                  delay: 0,

                  child: Text(
                    'Welcome',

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

                      padding: const EdgeInsets.symmetric(
                        horizontal: 35,
                        vertical: 50,
                      ),

                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,

                        children: [
                          _buildLabel(context, "Email"),

                          _buildGlassTextField(
                            hint: "example@example.com",
                            controller: _identifierController,
                          ),

                          const SizedBox(height: 25),

                          _buildLabel(context, "Password"),

                          _buildGlassTextField(
                            hint: "••••••••",

                            isPassword: true,

                            controller: _passwordController,

                            obscureText: _isObscured,

                            toggleVisibility: () {
                              HapticFeedback.selectionClick();

                              setState(() => _isObscured = !_isObscured);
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
                          Row(
                            children: [
                              Expanded(
                                child: _buildMainButtonInline(
                                  text: "Log In",

                                  color: Colors.white,

                                  textColor: Colors.black,

                                  onPressed: () async {
                                    final auth = AuthScope.of(context);

                                    final email = _identifierController.text
                                        .trim();

                                    final password = _passwordController.text;

                                    if (email.isEmpty || password.isEmpty) {
                                      setState(() {
                                        _errorText =
                                            'Please enter your email and password.';
                                      });

                                      return;
                                    }

                                    try {
                                      final isValid = await auth.login(
                                        email: email,
                                        password: password,
                                      );

                                      if (!mounted) return;

                                      if (isValid) {
                                        setState(() => _errorText = null);
                                        Navigator.pushAndRemoveUntil(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                const DashboardScreen(),
                                          ),
                                          (route) => false,
                                        );
                                      } else {
                                        setState(() {
                                          _errorText =
                                              'Invalid credentials. Please try again.';
                                        });
                                      }
                                    } on FirebaseAuthException catch (e) {
                                      if (!mounted) return;
                                      setState(() {
                                        _errorText = _getAuthErrorMessage(
                                          e.code,
                                        );
                                      });
                                    }
                                  },
                                ),
                              ),

                              if (_isBiometricAvailable &&
                                  _isFingerprintEnabled) ...[
                                const SizedBox(width: 14),
                                Expanded(
                                  child: _buildFingerprintIconButtonInline(
                                    busy: _fingerprintBusy,
                                    onPressed: _fingerprintBusy
                                        ? () {}
                                        : _signInWithFingerprint,
                                  ),
                                ),
                              ],
                            ],
                          ),

                          Center(
                            child: TextButton(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const ForgotPasswordScreen(),
                                  ),
                                );
                              },

                              child: Text(
                                "Forgot Password?",

                                style: GoogleFonts.leagueSpartan(
                                  color: FinwiseTheme.textPrimary(context),

                                  fontWeight: FontWeight.w600,

                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),

                          _buildMainButton(
                            text: "Sign Up",

                            color: kPrimaryPurple,

                            textColor: Colors.white,

                            onPressed: () {
                              Navigator.pushNamed(context, '/signup');
                            },
                          ),

                          const SizedBox(height: 40),

                          Center(
                            child: Text(
                              "or continue with",

                              style: GoogleFonts.leagueSpartan(
                                color: FinwiseTheme.textSecondary(context),

                                fontSize: 13,
                              ),
                            ),
                          ),

                          const SizedBox(height: 20),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,

                            children: [
                              _socialIcon(
                                Icons.g_mobiledata,
                                isGoogle: true,
                                busy: _googleBusy,
                                onTap: _signInWithGoogle,
                              ),
                            ],
                          ),

                          const SizedBox(height: 40),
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

  Future<void> _signInWithFingerprint() async {
    if (_fingerprintBusy) return;
    HapticFeedback.heavyImpact();

    setState(() {
      _fingerprintBusy = true;
      _errorText = null;
    });

    try {
      final can = await BiometricAuthService.instance.canAuthenticate();
      if (!can) {
        if (!mounted) return;
        setState(() => _fingerprintBusy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No fingerprint biometric available on this device.'),
          ),
        );
        return;
      }

      bool ok;
      try {
        ok = await BiometricAuthService.instance.authenticate(
          localizedReason: 'Authenticate using fingerprint to sign in.',
        );
      } on Exception catch (e) {
        if (!mounted) return;
        setState(() => _fingerprintBusy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fingerprint error: ${e.toString()}')),
        );
        return;
      }

      if (!mounted) return;

      if (!ok) {
        setState(() => _fingerprintBusy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fingerprint authentication failed or canceled.'),
          ),
        );
        return;
      }

      final stored = await FingerprintLoginService.instance.getStoredLogin();
      if (stored == null) {
        if (!mounted) return;
        setState(() => _fingerprintBusy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fingerprint login is not set up for this account.'),
          ),
        );
        return;
      }

      final auth = AuthScope.of(context);

      if (stored.backend == FingerprintLoginBackend.google) {
        try {
          final ok = await auth.signInWithGoogleBiometric(
            expectedEmail: stored.email,
          );
          if (!mounted) return;
          setState(() => _fingerprintBusy = false);
          if (ok) {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (context) => const DashboardScreen()),
              (route) => false,
            );
          }
        } on FirebaseAuthException catch (e) {
          if (!mounted) return;
          setState(() => _fingerprintBusy = false);
          setState(() => _errorText = _getAuthErrorMessage(e.code));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _getAuthErrorMessage(e.code),
                style: GoogleFonts.poppins(fontSize: 13),
              ),
            ),
          );
        } on PlatformException catch (e) {
          if (!mounted) return;
          setState(() => _fingerprintBusy = false);
          final msg = _googleSignInPlatformMessage(e);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(msg, style: GoogleFonts.poppins(fontSize: 13)),
            ),
          );
        } catch (e) {
          if (!mounted) return;
          setState(() => _fingerprintBusy = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Google sign-in failed: $e',
                style: GoogleFonts.poppins(fontSize: 13),
              ),
            ),
          );
        }
        return;
      }

      final password = stored.password;
      if (password == null || password.isEmpty) {
        if (!mounted) return;
        setState(() => _fingerprintBusy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fingerprint login is not set up for this account.'),
          ),
        );
        return;
      }

      final isValid = await auth.login(email: stored.email, password: password);

      if (!mounted) return;
      setState(() => _fingerprintBusy = false);

      if (isValid) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const DashboardScreen()),
          (route) => false,
        );
      } else {
        setState(() {
          _errorText = 'Invalid credentials. Please try again.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _fingerprintBusy = false);
      setState(() {
        _errorText = 'Could not sign in with fingerprint. (${e.runtimeType})';
      });
    }
  }

  // SMOOTHING UTILS

  Widget _fadeIn({
    required Widget child,
    int delay = 0,
    double slideOffset = 30,
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),

      duration: Duration(milliseconds: 800),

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
        tween: Tween(begin: 0.8, end: 1.0),

        duration: const Duration(seconds: 2),

        curve: Curves.elasticOut,

        builder: (context, value, child) =>
            Transform.scale(scale: value, child: child),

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
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),

      child: ClipRRect(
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
      ),
    );
  }

  Widget _buildFingerprintIconButtonInline({
    required bool busy,
    required VoidCallback onPressed,
  }) {
    return Container(
      height: 55,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: busy ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _inputFillColor(context),
          foregroundColor: _inputTextColor(context),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
        child: busy
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: _inputTextColor(context),
                ),
              )
            : Icon(
                Icons.fingerprint_rounded,
                size: 28,
                color: _inputTextColor(context),
              ),
      ),
    );
  }

  Widget _buildMainButtonInline({
    required String text,
    required Color color,
    required Color textColor,
    required VoidCallback onPressed,
  }) {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          if (color == Colors.white)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: textColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
        child: Text(
          text,
          style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildMainButton({
    required String text,
    required Color color,
    required Color textColor,
    required VoidCallback onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 8),

      child: Container(
        height: 55,

        width: double.infinity,

        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),

          boxShadow: [
            if (color == Colors.white)
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
          ],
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

            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
          ),

          child: Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(BuildContext context, String text) {
    return Padding(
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
  }

  String _getAuthErrorMessage(String code) {
    switch (code) {
      case 'user-not-found':
      case 'invalid-credential':
      case 'wrong-password':
        return 'Invalid email or password. Please try again.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'google-missing-id-token':
        return 'Google sign-in needs setup: add Web OAuth client ID or SHA-1 in Firebase.';
      case 'operation-not-allowed':
        return 'This sign-in method is disabled. Enable Google in Firebase Authentication.';
      case 'unauthorized-domain':
        return AuthService.allowedDomainMessage();
      case 'google-sign-in-canceled':
        return 'Google sign-in was canceled.';
      case 'google-account-mismatch':
        return 'Use the same Google account you used when enabling fingerprint login.';
      default:
        return 'Login failed. Please try again.';
    }
  }

  /// Play Services [ApiException] 10 = DEVELOPER_ERROR (SHA-1 / package mismatch).
  String _googleSignInPlatformMessage(PlatformException e) {
    final raw = '${e.message ?? ''} ${e.code}'.toLowerCase();
    if (raw.contains('apiexception: 10') ||
        raw.contains('statuscode=10') ||
        raw.contains('developer_error')) {
      return 'Google sign-in config error: add this device’s debug SHA-1 in '
          'Firebase (Project settings → Your Android app), then download a new '
          'google-services.json. Run: cd android && ./gradlew signingReport';
    }
    return 'Google sign-in: ${e.message ?? e.code}';
  }

  Future<void> _signInWithGoogle() async {
    if (_googleBusy) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _googleBusy = true;
      _errorText = null;
    });
    final auth = AuthScope.of(context);
    try {
      final ok = await auth.signInWithGoogle();
      if (!mounted) return;
      if (ok) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const DashboardScreen()),
          (route) => false,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorText = _getAuthErrorMessage(e.code));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _getAuthErrorMessage(e.code),
            style: GoogleFonts.poppins(fontSize: 13),
          ),
        ),
      );
    } on PlatformException catch (e) {
      if (!mounted) return;
      final msg = _googleSignInPlatformMessage(e);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg, style: GoogleFonts.poppins(fontSize: 13))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Google sign-in failed: $e',
            style: GoogleFonts.poppins(fontSize: 13),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  Widget _socialIcon(
    IconData icon, {
    bool isGoogle = false,
    bool busy = false,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: busy
          ? null
          : () {
              if (onTap != null) {
                onTap();
              } else {
                HapticFeedback.mediumImpact();
              }
            },
      borderRadius: BorderRadius.circular(50),
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: const Color(0xFF0E3E3E).withValues(alpha: 0.2),
          ),
        ),
        child: busy
            ? const Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : Icon(
                icon,
                size: isGoogle ? 35 : 25,
                color: const Color(0xFF0E3E3E),
              ),
      ),
    );
  }
}
