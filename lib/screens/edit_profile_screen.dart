import 'package:flutter/material.dart';
import '../theme/finwise_theme.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'custom_nav_bar.dart';
import 'custom_chatbot_fab.dart';
import '../services/auth_service.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  // Same Brand Palette for consistency
  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);
  static const kFormBg = Color(0xFFF3F2FF);
  static const kFieldBg = Color(0xFF5E5F92);
  static const kAccentPurple = Color(0xFF5E5F92);

  bool darkTheme = false;
  bool _isSaving = false;
  late AuthService _auth;
  bool _authBound = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_authBound) {
      _auth = AuthScope.of(context);
      _authBound = true;
    }
  }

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
                _buildAppBar(), // Now identical to Home Screen
                const SizedBox(height: 10),
                
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    alignment: Alignment.topCenter,
                    children: [
                      // White Panel
                      Positioned.fill(
                        top: 60,
                        child: Container(
                        decoration: BoxDecoration(
                          color: FinwiseTheme.formBg(context),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(60),
                            topRight: Radius.circular(60),
                          ),
                        ),
                        child: ListenableBuilder(
                          listenable: _auth,
                          builder: (context, _) {
                            final user = _auth.currentUser;
                            final fullName = (user?.fullName ?? '').trim().isNotEmpty ? user!.fullName : 'User';
                            final email = user?.email ?? '';
                            return _fadeIn(
                              delay: 200,
                              child: SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                padding: const EdgeInsets.symmetric(horizontal: 30),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 80),
                                    Center(
                                      child: Column(
                                        children: [
                                          Text(fullName, style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.bold, color: FinwiseTheme.textPrimary(context))),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 30),
                                    Text("Account Settings", style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: FinwiseTheme.textPrimary(context))),
                                    const SizedBox(height: 20),
                                    
                                    _buildEditableField(
                                      label: "Full Name",
                                      value: fullName,
                                      onTap: _isSaving ? null : _onEditFullName,
                                    ),
                                    _buildEditableField(
                                      label: "Email Address",
                                      value: email.isNotEmpty ? email : "example@example.com",
                                      onTap: _isSaving ? null : _onEditEmail,
                                    ),
                                
                                _buildToggleTile("Turn Dark Theme", darkTheme, (val) => setState(() => darkTheme = val)),
                                    const SizedBox(height: 120),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      ),
                      
                      // Floating Avatar with Camera Overlay
                      Align(
                        alignment: Alignment.topCenter,
                        child: _fadeIn(
                          delay: 100,
                          slideOffset: -20,
                          child: Stack(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 4),
                                ),
                                child: const CircleAvatar(
                                  radius: 60,
                                  backgroundColor: Color(0xFFE0E0E0),
                                  child: Icon(Icons.person, size: 80, color: Colors.white),
                                ),
                              ),
                              Positioned(
                                bottom: 5,
                                right: 5,
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                                  child: Icon(Icons.camera_alt_outlined, size: 18, color: FinwiseTheme.textPrimary(context).withOpacity(0.5)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Matches Home Screen AppBar exactly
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
          Text("Edit My Profile", style: GoogleFonts.poppins(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildEditableField({
    required String label,
    required String value,
    required VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w500, color: FinwiseTheme.textPrimary(context))),
          const SizedBox(height: 8),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                decoration: BoxDecoration(
                  color: kFieldBg,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        value,
                        style: GoogleFonts.poppins(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                        ),
                      ),
                    ),
                    if (_isSaving)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    else
                      const Icon(Icons.edit_outlined, color: Colors.white70, size: 18),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _onEditFullName() async {
    HapticFeedback.selectionClick();
    final updatedName = await _showDoubleEntryDialog(
      title: 'Update Full Name',
      subtitle: 'Enter your new full name twice to confirm.',
      firstLabel: 'New full name',
      secondLabel: 'Confirm full name',
      isEmail: false,
    );

    if (updatedName == null) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _auth.updateFullName(updatedName);
      _showMessage('Full name updated successfully.');
    } on FirebaseAuthException catch (e) {
      _showMessage(_mapAuthError(e.code), isError: true);
    } catch (_) {
      _showMessage('Could not update full name right now.', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _onEditEmail() async {
    HapticFeedback.selectionClick();
    final updatedEmail = await _showDoubleEntryDialog(
      title: 'Update Email Address',
      subtitle: 'Enter your new email twice to confirm.',
      firstLabel: 'New email',
      secondLabel: 'Confirm email',
      isEmail: true,
    );

    if (updatedEmail == null) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _auth.updateEmail(updatedEmail);
      _showMessage('Verification email sent. Confirm it to finalize your new email.');
    } on FirebaseAuthException catch (e) {
      _showMessage(_mapAuthError(e.code), isError: true);
    } catch (_) {
      _showMessage('Could not update email right now.', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<String?> _showDoubleEntryDialog({
    required String title,
    required String subtitle,
    required String firstLabel,
    required String secondLabel,
    required bool isEmail,
  }) async {
    final firstController = TextEditingController();
    final secondController = TextEditingController();
    String? errorText;

    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: FinwiseTheme.cardOnForm(context),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
              insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              title: Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  color: FinwiseTheme.textPrimary(context),
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subtitle,
                      style: GoogleFonts.poppins(
                        color: FinwiseTheme.textPrimary(context).withOpacity(0.75),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _buildDialogField(
                      label: firstLabel,
                      controller: firstController,
                      keyboardType: isEmail ? TextInputType.emailAddress : TextInputType.name,
                    ),
                    const SizedBox(height: 10),
                    _buildDialogField(
                      label: secondLabel,
                      controller: secondController,
                      keyboardType: isEmail ? TextInputType.emailAddress : TextInputType.name,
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
                  child: Text('Cancel', style: GoogleFonts.poppins(color: kAccentPurple)),
                ),
                ElevatedButton(
                  onPressed: () {
                    final first = firstController.text.trim();
                    final second = secondController.text.trim();

                    if (first.isEmpty || second.isEmpty) {
                      setDialogState(() => errorText = 'Both fields are required.');
                      return;
                    }
                    if (first != second) {
                      setDialogState(() => errorText = 'Entries do not match.');
                      return;
                    }
                    if (isEmail && !_isValidEmail(first)) {
                      setDialogState(() => errorText = 'Please enter a valid email address.');
                      return;
                    }

                    Navigator.pop(dialogContext, first);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kDeepBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  child: Text('Save', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
                ),
              ],
            );
          },
        );
      },
    );

    // Do not dispose here immediately after pop; route transition can still
    // schedule one more frame that touches these controllers.
    return result;
  }

  Widget _buildDialogField({
    required String label,
    required TextEditingController controller,
    required TextInputType keyboardType,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: GoogleFonts.poppins(color: Colors.white, fontSize: 13),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.poppins(color: Colors.white70, fontSize: 12),
        filled: true,
        fillColor: kFieldBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  bool _isValidEmail(String email) {
    final pattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    return pattern.hasMatch(email);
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

  String _mapAuthError(String code) {
    switch (code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'email-already-in-use':
        return 'That email is already in use.';
      case 'requires-recent-login':
        return 'Please log in again before changing your email.';
      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';
      case 'no-current-user':
        return 'No signed in user found.';
      default:
        return 'Something went wrong. Please try again.';
    }
  }

  Widget _buildToggleTile(String title, bool value, Function(bool) onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600, color: FinwiseTheme.textPrimary(context))),
          Switch(
            value: value,
            onChanged: (val) {
              HapticFeedback.lightImpact();
              onChanged(val);
            },
            activeColor: kDeepBlue,
          ),
        ],
      ),
    );
  }

  Widget _fadeIn({required Widget child, int delay = 0, double slideOffset = 30}) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutQuart,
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

  // Opacity wrap added to avoid "opacity parameter" build error
  Widget _buildAnimatedBubble({required double left, required double top, required double size, required List<Color> colors}) {
    return Positioned(
      left: left,
      top: top,
      child: Opacity(
        opacity: 0.5,
        child: Container(
          width: size, height: size,
          decoration: ShapeDecoration(
            gradient: LinearGradient(colors: colors),
            shape: const OvalBorder(),
          ),
        ),
      ),
    );
  }
}