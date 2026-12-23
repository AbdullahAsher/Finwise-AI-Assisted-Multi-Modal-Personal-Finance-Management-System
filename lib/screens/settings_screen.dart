import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../theme/finwise_theme.dart';
import '../services/auth_service.dart';
import '../services/theme_service.dart';
import 'custom_nav_bar.dart';
import 'custom_chatbot_fab.dart';
import 'notifcation_settings_screen.dart';
import 'login_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);
  static const kIconPurple = Color(0xFF5E5F92);
  bool _isDeletingAccount = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      bottomNavigationBar: const CustomBottomNavBar(selectedIndex: -1),
      floatingActionButton: const CustomChatbotFAB(),
      body: Stack(
        children: [
          // Background gradient
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: FinwiseTheme.gradientColors(context),
              ),
            ),
          ),

          // 2. BACKGROUND BUBBLES (Elastic animation strictly for bubbles)
          _buildAnimatedBubble(
            left: -329, 
            top: -446, 
            size: 700, 
            colors: [const Color(0xFF191A4C), const Color(0xFF2A2B7F), const Color(0xFF3A3CB2)]
          ),
          _buildAnimatedBubble(
            left: -225, 
            top: -342, 
            size: 492, 
            colors: [const Color(0xFF9599D3), const Color(0xFF6C71B3), const Color(0xFF444993)]
          ),

          // Main content
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildAppBar(),
                const SizedBox(height: 10),
                
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.only(top: 20),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: FinwiseTheme.formBg(context),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(60),
                        topRight: Radius.circular(60),
                      ),
                    ),
                    child: _fadeIn(
                      delay: 200, // Smooth slide up for menu items
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 30),
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 40),
                              Text(
                                "Settings",
                                style: GoogleFonts.poppins(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: FinwiseTheme.textPrimary(context),
                                ),
                              ),
                              const SizedBox(height: 24),
                              _buildAppearanceSection(context),
                              // Menu Items matching Security Screen style
                              _buildSettingsOption(
                                Icons.notifications_none,
                                "Notification Settings",
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => const NotificationSettingsScreen(),
                                    ),
                                  );
                                },
                              ),
                              _buildSettingsOption(
                                Icons.person_outline,
                                "Delete Account",
                                onTap: _isDeletingAccount ? null : _handleDeleteAccount,
                                isDestructive: true,
                              ),
                            ],
                          ),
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
            onTap: () => Navigator.maybePop(context),
            child: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          Text("Settings", style: GoogleFonts.poppins(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600)),

        ],
      ),
    );
  }

  Future<void> _handleDeleteAccount() async {
    HapticFeedback.mediumImpact();
    final confirmedPassword = await _showDeleteAccountDialog();
    if (confirmedPassword == null) {
      return;
    }

    setState(() => _isDeletingAccount = true);
    try {
      await AuthScope.read(context).deleteAccount(password: confirmedPassword);
      if (!mounted) {
        return;
      }
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      _showMessage(_mapDeleteError(e.code), isError: true);
    } catch (_) {
      _showMessage('Unable to delete account right now.', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isDeletingAccount = false);
      }
    }
  }

  Future<String?> _showDeleteAccountDialog() async {
    final passwordController = TextEditingController();
    final confirmationController = TextEditingController();
    bool obscurePassword = true;
    String? errorText;

    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: FinwiseTheme.cardOnForm(context),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
              title: Text(
                'Delete Account',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  color: Colors.redAccent,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'This permanently deletes your account and local data. Enter your password and type DELETE to confirm.',
                      style: GoogleFonts.poppins(
                        color: FinwiseTheme.textPrimary(context).withOpacity(0.75),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: passwordController,
                      obscureText: obscurePassword,
                      style: GoogleFonts.poppins(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        labelStyle: GoogleFonts.poppins(color: Colors.white70, fontSize: 12),
                        filled: true,
                        fillColor: kIconPurple,
                        suffixIcon: IconButton(
                          onPressed: () => setDialogState(() => obscurePassword = !obscurePassword),
                          icon: Icon(
                            obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            color: Colors.white70,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: confirmationController,
                      style: GoogleFonts.poppins(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: 'Type DELETE to confirm',
                        labelStyle: GoogleFonts.poppins(color: Colors.white70, fontSize: 12),
                        filled: true,
                        fillColor: kIconPurple,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorText!,
                        style: GoogleFonts.poppins(color: Colors.redAccent, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              actionsAlignment: MainAxisAlignment.center,
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text('Cancel', style: GoogleFonts.poppins(color: kIconPurple)),
                ),
                ElevatedButton(
                  onPressed: () {
                    final password = passwordController.text;
                    final confirmation = confirmationController.text.trim();
                    if (password.isEmpty) {
                      setDialogState(() => errorText = 'Password is required.');
                      return;
                    }
                    if (confirmation != 'DELETE') {
                      setDialogState(() => errorText = 'Type DELETE exactly to confirm.');
                      return;
                    }
                    Navigator.pop(dialogContext, password);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  child: Text('Delete', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.poppins()),
        backgroundColor: isError ? Colors.redAccent : kDeepBlue,
      ),
    );
  }

  String _mapDeleteError(String code) {
    switch (code) {
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect password. Please try again.';
      case 'requires-recent-login':
        return 'Please log in again before deleting your account.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'no-current-user':
        return 'No signed in user found.';
      default:
        return 'Unable to delete account right now.';
    }
  }

  Widget _buildSettingsOption(IconData icon, String title, {VoidCallback? onTap, bool isDestructive = false}) {
    return Column(
      children: [
        InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            onTap?.call();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Row(
              children: [
                // Rounded Icon Container from Settings
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDestructive ? Colors.redAccent : kIconPurple,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 20),
                Text(
                  title, 
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: isDestructive ? Colors.redAccent : FinwiseTheme.textPrimary(context),
                  )
                ),
                const Spacer(),
                Icon(
                  Icons.arrow_forward_ios,
                  size: 18,
                  color: isDestructive ? Colors.redAccent : FinwiseTheme.textPrimary(context),
                ),
              ],
            ),
          ),
        ),
        Divider(height: 1, color: kIconPurple.withOpacity(0.25), thickness: 1.2),
      ],
    );
  }

  Widget _buildAppearanceSection(BuildContext context) {
    final themeSvc = context.watch<ThemeService>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Appearance',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: FinwiseTheme.textSecondary(context),
          ),
        ),
        const SizedBox(height: 12),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment<ThemeMode>(
              value: ThemeMode.system,
              label: Text('System'),
              icon: Icon(Icons.brightness_auto, size: 18),
            ),
            ButtonSegment<ThemeMode>(
              value: ThemeMode.light,
              label: Text('Light'),
              icon: Icon(Icons.light_mode, size: 18),
            ),
            ButtonSegment<ThemeMode>(
              value: ThemeMode.dark,
              label: Text('Dark'),
              icon: Icon(Icons.dark_mode, size: 18),
            ),
          ],
          selected: {themeSvc.themeMode},
          onSelectionChanged: (next) {
            if (next.isEmpty) return;
            themeSvc.setThemeMode(next.first);
          },
          style: ButtonStyle(
            visualDensity: VisualDensity.compact,
            side: WidgetStateProperty.all(BorderSide(color: kIconPurple.withOpacity(0.35))),
          ),
        ),
        const SizedBox(height: 28),
        Divider(height: 1, color: kIconPurple.withOpacity(0.25), thickness: 1.2),
        const SizedBox(height: 20),
      ],
    );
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

  Widget _buildAnimatedBubble({required double left, required double top, required double size, required List<Color> colors}) {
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
          child: child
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
}