import 'package:flutter/material.dart';
import '../theme/finwise_theme.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'custom_nav_bar.dart'; // Your imported nav bar
import '../services/auth_service.dart';
import '../services/face_id_service.dart';
import 'add_faceid_screen.dart';
import 'faceid_detail_screen.dart';

class FaceIDScreen extends StatefulWidget {
  const FaceIDScreen({super.key});

  @override
  State<FaceIDScreen> createState() => _FaceIDScreenState();
}

class _FaceIDScreenState extends State<FaceIDScreen> {
  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);
  static const kFormBg = Color(0xFFF3F2FF);
  FaceIdRecord? _faceIdRecord;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadFaceId();
    });
  }

  Future<void> _loadFaceId() async {
    final auth = AuthScope.read(context);
    final identifier = auth.currentUser?.uid ?? auth.currentUser?.email;
    if (identifier == null || identifier.isEmpty) {
      if (!mounted) {
        return;
      }
      setState(() {
        _faceIdRecord = null;
        _isLoading = false;
      });
      return;
    }

    final record = await FaceIdService.instance.loadForUser(identifier);
    if (!mounted) {
      return;
    }
    setState(() {
      _faceIdRecord = record;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      bottomNavigationBar: const CustomBottomNavBar(selectedIndex: -1),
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

          // 2. BACKGROUND BUBBLES (Elastic scale animation strictly for bubbles)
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
                      delay: 200, // Smooth slide up for the list items
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 30),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 40),
                            if (_isLoading)
                              const Center(
                                child: Padding(
                                  padding: EdgeInsets.only(top: 40),
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            else ...[
                              if (_faceIdRecord != null)
                                _buildFaceIDTile(
                                  icon: Icons.face_retouching_natural,
                                  title: _faceIdRecord!.label,
                                  iconBg: const Color(0xFF81C9CC),
                                  onTap: () async {
                                    final changed = await Navigator.push<bool>(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => FaceDetailScreen(label: _faceIdRecord!.label),
                                      ),
                                    );
                                    if (changed == true) {
                                      await _loadFaceId();
                                    }
                                  },
                                )
                              else ...[
                                Text(
                                  'No Face ID saved yet.',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    color: FinwiseTheme.textPrimary(context).withOpacity(0.6),
                                  ),
                                ),
                                const SizedBox(height: 15),
                              ],
                              _buildFaceIDTile(
                                icon: Icons.add,
                                title: _faceIdRecord == null ? 'Add A Face ID' : 'Replace Face ID',
                                iconBg: const Color(0xFF3EC5BE),
                                onTap: () async {
                                  final added = await Navigator.push<bool>(
                                    context,
                                    MaterialPageRoute(builder: (context) => const AddFaceidScreen()),
                                  );
                                  if (added == true) {
                                    await _loadFaceId();
                                  }
                                },
                              ),
                            ],
                          ],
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
          Text("Face ID", style: GoogleFonts.poppins(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildFaceIDTile({required IconData icon, required String title, required Color iconBg, VoidCallback? onTap}) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap?.call();
      },
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            // Styled Icon Container
            Container(
              height: 55,
              width: 55,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(icon, color: Colors.white, size: 30),
            ),
            const SizedBox(width: 20),
            Text(
              title, 
              style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: FinwiseTheme.textPrimary(context))
            ),
            const Spacer(),
            Icon(Icons.arrow_forward_ios, size: 18, color: FinwiseTheme.textPrimary(context)),
          ],
        ),
      ),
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