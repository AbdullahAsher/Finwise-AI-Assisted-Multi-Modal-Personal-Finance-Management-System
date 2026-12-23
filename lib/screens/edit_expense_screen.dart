import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/finwise_theme.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'custom_nav_bar.dart';
import 'custom_chatbot_fab.dart';
import 'ocr_screen.dart';
import '../models/receipt_capture_result.dart';
import '../services/auth_service.dart';
import '../services/hybrid_voice_expense_service.dart';
import '../services/transaction_service.dart';

class EditExpenseScreen extends StatefulWidget {
  const EditExpenseScreen({super.key, required this.entry});

  final TransactionEntry entry;

  @override
  State<EditExpenseScreen> createState() => _EditExpenseScreenState();
}

class _EditExpenseScreenState extends State<EditExpenseScreen> with TickerProviderStateMixin {
  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);
  static const kAccentPurple = Color(0xFF5E5F92);

  final TextEditingController _dateController = TextEditingController();
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _notesController;
  
  DateTime _selectedDate = DateTime.now();
  late String _selectedCategory;
  String? _aiSuggestedCategory;
  static const List<String> _savingsGoals = [
    'Travel',
    'New House',
    'Car',
    'Wedding',
    'Salary',
    'Others',
    'More',
  ];
  late String _selectedSavingsGoal;

  // Voice (push-to-talk)
  bool isListening = false;
  String _voiceStatusTitle = 'Listening…';
  String _voiceStatusSubtitle = 'Release when you are done speaking';
  Completer<void>? _voiceReleaseCompleter;
  bool _voiceUserCancelled = false;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.entry.dateTime;
    _dateController.text = _formatDate(_selectedDate);
    _titleController = TextEditingController(text: widget.entry.title);
    _amountController = TextEditingController(text: widget.entry.amount.abs().toStringAsFixed(2));
    _notesController = TextEditingController(text: widget.entry.description ?? '');
    _selectedCategory = widget.entry.category;
    _selectedSavingsGoal = widget.entry.savingsGoal ?? _savingsGoals.first;
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _dateController.dispose();
    _titleController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _onVoicePointerDown(PointerDownEvent event) {
    if (isListening) return;
    _voiceUserCancelled = false;
    _voiceReleaseCompleter = Completer<void>();
    final sessionEnded = _voiceReleaseCompleter!.future;
    setState(() {
      isListening = true;
      _voiceStatusTitle = 'Listening…';
      _voiceStatusSubtitle = 'Release when you are done speaking';
    });
    HapticFeedback.mediumImpact();
    _runVoicePushSession(sessionEnded);
  }

  void _onVoicePointerUp(PointerUpEvent event) {
    _signalVoiceRelease();
  }

  void _onVoicePointerCancel(PointerCancelEvent event) {
    _signalVoiceRelease();
  }

  void _signalVoiceRelease() {
    final c = _voiceReleaseCompleter;
    if (c != null && !c.isCompleted) {
      c.complete();
    }
  }

  Future<void> _runVoicePushSession(Future<void> sessionEnded) async {
    try {
      final result = await HybridVoiceExpenseService.instance.captureAndParseExpensePushToTalk(
        sessionEnded: sessionEnded,
        wasCancelled: () => _voiceUserCancelled,
        onPartialTranscript: (partial) {
          if (!mounted) return;
          setState(() => _voiceStatusSubtitle = partial);
        },
      );
      if (!mounted) return;

      if (_voiceUserCancelled) {
        setState(() => isListening = false);
        return;
      }

      if (result == null) {
        setState(() => isListening = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not understand voice input. Please try again.')),
        );
        return;
      }

      setState(() {
        _voiceStatusTitle = result.usedWhisperFallback ? 'Refining with AI…' : 'Processing…';
        _voiceStatusSubtitle = result.transcript;
      });

      if (!result.isValid) {
        setState(() => isListening = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not extract amount/category. Please try again.')),
        );
        return;
      }

      setState(() {
        _amountController.text = result.amount!.toStringAsFixed(2);
        _titleController.text = result.title;
        _notesController.text = result.note ?? result.transcript;
        _aiSuggestedCategory = result.aiSuggestedCategory ?? result.category;
        if (result.category != null && TransactionService.categories.contains(result.category)) {
          _selectedCategory = result.category!;
        }
        isListening = false;
      });
    } finally {
      _voiceReleaseCompleter = null;
      if (mounted && isListening) {
        setState(() => isListening = false);
      }
    }
  }

  // Date Logic
  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: kAccentPurple,
              onPrimary: Colors.white,
              onSurface: FinwiseTheme.textPrimary(context),
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _dateController.text = _formatDate(picked);
      });
    }
  }

  String _formatDate(DateTime date) {
    const months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
    return "${months[date.month - 1]} ${date.day}, ${date.year}";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      bottomNavigationBar: const CustomBottomNavBar(selectedIndex: 2),
      floatingActionButton: const CustomChatbotFAB(),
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

          _buildAnimatedBubble(left: -329, top: -446, size: 700, colors: [kDeepBlue, const Color(0xFF3A3CB2)]),
          _buildAnimatedBubble(left: -225, top: -342, size: 492, colors: [const Color(0xFF9599D3), const Color(0xFF444993)]),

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
                      borderRadius: BorderRadius.only(topLeft: Radius.circular(60), topRight: Radius.circular(60)),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 40),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _fadeIn(
                            delay: 100,
                            child: Row(
                              children: [
                                Expanded(
                                  child: _buildActionBtn(
                                    label: "Rescan",
                                    icon: Icons.refresh_rounded,
                                    onTap: () async {
                                      final result = await Navigator.push<ReceiptCaptureResult?>(
                                        context,
                                        MaterialPageRoute(builder: (context) => const OcrScreen()),
                                      );
                                      if (!mounted || result == null) return;
                                      setState(() {
                                        _amountController.text = result.amount.abs().toStringAsFixed(2);
                                        if (result.title != null && result.title!.isNotEmpty) {
                                          _titleController.text = result.title!;
                                        }
                                        if (result.notes != null && result.notes!.isNotEmpty) {
                                          _notesController.text = result.notes!;
                                        }
                                        if (result.suggestedCategory != null &&
                                            TransactionService.categories.contains(result.suggestedCategory)) {
                                          _selectedCategory = result.suggestedCategory!;
                                        }
                                      });
                                    },
                                  ),
                                ),
                                const SizedBox(width: 15),
                                Expanded(
                                  child: Listener(
                                    behavior: HitTestBehavior.opaque,
                                    onPointerDown: _onVoicePointerDown,
                                    onPointerUp: _onVoicePointerUp,
                                    onPointerCancel: _onVoicePointerCancel,
                                    child: _buildVoicePushActionTile(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          
                          const SizedBox(height: 35),
                          _buildInputField("Date", "Select date", suffixIcon: Icons.calendar_month, controller: _dateController, readOnly: true, onTap: _selectDate),
                          const SizedBox(height: 25),
                          _buildCategoryDropdown(),
                          if (_aiSuggestedCategory != null) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: kTealGreen.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: kTealGreen.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.auto_awesome,
                                    size: 16,
                                    color: kTealGreen,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      "Suggested Category: $_aiSuggestedCategory",
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: FinwiseTheme.textPrimary(
                                          context,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (_selectedCategory == 'Savings') ...[
                            const SizedBox(height: 25),
                            _buildSavingsGoalDropdown(),
                          ],
                          const SizedBox(height: 25),
                          _buildInputField("Amount", "Rs 0.00", controller: _amountController),
                          const SizedBox(height: 25),
                          _buildInputField("Expense Title", "Dinner", controller: _titleController),
                          const SizedBox(height: 25),
                          _buildInputField("Notes", "Enter message here...", isTextArea: true, controller: _notesController),
                          const SizedBox(height: 40),
                          
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () async {
                                    await _deleteEntry();
                                  },
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(color: Colors.redAccent),
                                    minimumSize: const Size(0, 50),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                                  ),
                                  child: Text("Delete", style: GoogleFonts.poppins(color: Colors.redAccent, fontWeight: FontWeight.w600)),
                                ),
                              ),
                              const SizedBox(width: 15),
                              Expanded(
                                flex: 2,
                                child: ElevatedButton(
                                  onPressed: () async {
                                    HapticFeedback.mediumImpact();
                                    await _updateEntry();
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: kDeepBlue, 
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(0, 50),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                                    elevation: 2,
                                  ),
                                  child: Text("Update Changes", style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 100),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (isListening) _buildListeningOverlay(),
        ],
      ),
    );
  }

  // CUSTOM WIDGETS

  Widget _buildActionBtn({required String label, required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15),
        decoration: BoxDecoration(
          color: kAccentPurple.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: kAccentPurple.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, color: kAccentPurple, size: 24),
            const SizedBox(height: 8),
            Text(label, style: GoogleFonts.poppins(color: kAccentPurple, fontWeight: FontWeight.w600, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _buildVoicePushActionTile() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 15),
      decoration: BoxDecoration(
        color: kAccentPurple.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kAccentPurple.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Icon(Icons.mic_none_rounded, color: kAccentPurple, size: 24),
          const SizedBox(height: 8),
          Text(
            'Push to speak',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(color: kAccentPurple, fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            'Hold, then release',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(color: kAccentPurple.withValues(alpha: 0.75), fontWeight: FontWeight.w500, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildListeningOverlay() {
    return Container(
      color: kDeepBlue.withValues(alpha: 0.85),
      width: double.infinity,
      height: double.infinity,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ScaleTransition(
            scale: _pulseController,
            child: Container(
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(
                color: kTealGreen.withValues(alpha: 0.2),
                shape: BoxShape.circle,
                border: Border.all(color: kTealGreen, width: 2),
              ),
              child: const Icon(Icons.mic, color: kTealGreen, size: 60),
            ),
          ),
          const SizedBox(height: 30),
          Text(_voiceStatusTitle, style: GoogleFonts.poppins(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(_voiceStatusSubtitle, textAlign: TextAlign.center, style: GoogleFonts.poppins(color: Colors.white70, fontSize: 14)),
          ),
          const SizedBox(height: 50),
          TextButton(
            onPressed: () {
              _voiceUserCancelled = true;
              _signalVoiceRelease();
            },
            child: Text("Cancel", style: GoogleFonts.poppins(color: Colors.redAccent, fontSize: 16)),
          )
        ],
      ),
    );
  }

  Widget _buildInputField(String label, String placeholder, {IconData? suffixIcon, bool isTextArea = false, TextEditingController? controller, bool readOnly = false, VoidCallback? onTap}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: FinwiseTheme.textPrimary(context).withValues(alpha: 0.8))),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
          decoration: BoxDecoration(color: FinwiseTheme.cardOnForm(context), borderRadius: BorderRadius.circular(20)),
          child: TextField(
            controller: controller,
            maxLines: isTextArea ? 4 : 1,
            readOnly: readOnly,
            onTap: onTap,
            style: GoogleFonts.poppins(color: FinwiseTheme.textPrimary(context), fontSize: 15),
            decoration: InputDecoration(
              hintText: placeholder,
              hintStyle: GoogleFonts.poppins(color: FinwiseTheme.textSecondary(context), fontSize: 14),
              border: InputBorder.none,
              suffixIcon: suffixIcon != null ? Icon(suffixIcon, color: kAccentPurple, size: 20) : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Category", style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: FinwiseTheme.textPrimary(context).withValues(alpha: 0.8))),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
          decoration: BoxDecoration(color: FinwiseTheme.cardOnForm(context), borderRadius: BorderRadius.circular(20)),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedCategory,
              isExpanded: true,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, color: kAccentPurple),
              style: GoogleFonts.poppins(color: FinwiseTheme.textPrimary(context), fontSize: 15),
              items: TransactionService.categories
                  .map((category) => DropdownMenuItem<String>(
                        value: category,
                        child: Text(category),
                      ))
                  .toList(),
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                setState(() {
                  _selectedCategory = value;
                  if (_selectedCategory == 'Savings' && _selectedSavingsGoal.isEmpty) {
                    _selectedSavingsGoal = _savingsGoals.first;
                  }
                });
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSavingsGoalDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Savings Goal", style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: FinwiseTheme.textPrimary(context).withValues(alpha: 0.8))),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
          decoration: BoxDecoration(color: FinwiseTheme.cardOnForm(context), borderRadius: BorderRadius.circular(20)),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedSavingsGoal,
              isExpanded: true,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, color: kAccentPurple),
              style: GoogleFonts.poppins(color: FinwiseTheme.textPrimary(context), fontSize: 15),
              items: _savingsGoals
                  .map((goal) => DropdownMenuItem<String>(
                        value: goal,
                        child: Text(goal),
                      ))
                  .toList(),
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                setState(() {
                  _selectedSavingsGoal = value;
                });
              },
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _updateEntry() async {
    final auth = AuthScope.of(context);
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      return;
    }

    final title = _titleController.text.trim();
    final rawAmount = _amountController.text.trim().replaceAll(',', '');
    final notes = _notesController.text.trim();

    if (title.isEmpty || rawAmount.isEmpty) {
      return;
    }

    final cleanedAmount = rawAmount.replaceAll(RegExp('rs', caseSensitive: false), '').replaceAll('\$', '').trim();
    final parsed = double.tryParse(cleanedAmount);
    if (parsed == null) {
      return;
    }

    final now = DateTime.now();
    final dateTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      now.hour,
      now.minute,
    );

    final updated = widget.entry.copyWith(
      title: title,
      category: _selectedCategory,
      savingsGoal: _selectedCategory == 'Savings' ? _selectedSavingsGoal : null,
      amount: -parsed.abs(),
      dateTime: dateTime,
      description: notes.isEmpty ? null : notes,
    );

    await TransactionService.instance.updateForUser(email, updated);

    if (!mounted) {
      return;
    }

    Navigator.pop(context, true);
  }

  Future<void> _deleteEntry() async {
    final auth = AuthScope.of(context);
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      return;
    }

    await TransactionService.instance.deleteForUser(email, widget.entry.id);

    if (!mounted) {
      return;
    }

    Navigator.pop(context, true);
  }

  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(onTap: () => Navigator.maybePop(context), child: const Icon(Icons.close, color: Colors.white)),
          Text("Edit Expense", style: GoogleFonts.poppins(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600)),
          const Icon(Icons.check, color: Colors.white, size: 22),
        ],
      ),
    );
  }

  Widget _fadeIn({required Widget child, int delay = 0}) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 800),
      builder: (context, value, child) => Opacity(opacity: value, child: Transform.translate(offset: Offset(0, 30 * (1 - value)), child: child)),
      child: child,
    );
  }

  Widget _buildAnimatedBubble({required double left, required double top, required double size, required List<Color> colors}) {
    return Positioned(
      left: left, top: top,
      child: Opacity(
        opacity: 0.4, 
        child: Container(
          width: size, 
          height: size, 
          decoration: ShapeDecoration(
            gradient: LinearGradient(colors: colors), // Fixed: Now uses the passed colors
            shape: const OvalBorder(),
          ),
        ),
      ),
    );
  }
}
