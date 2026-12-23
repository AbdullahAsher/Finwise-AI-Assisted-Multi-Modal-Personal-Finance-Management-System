import 'dart:async';

import 'package:flutter/material.dart';
import '../theme/finwise_theme.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'custom_nav_bar.dart';
import 'custom_chatbot_fab.dart';
import 'ocr_screen.dart';
import '../models/receipt_capture_result.dart';
import '../models/voice_expense_parse_result.dart';
import '../services/auth_service.dart';
import '../services/ai_transaction_category_service.dart';
import '../services/budget_service.dart';
import '../services/transaction_service.dart';
import '../services/category_suggester_service.dart';
import '../services/hybrid_voice_expense_service.dart';
import '../services/savings_service.dart';

class AddExpensesScreen extends StatefulWidget {
  const AddExpensesScreen({super.key});

  @override
  State<AddExpensesScreen> createState() => _AddExpensesScreenState();
}

class _AddExpensesScreenState extends State<AddExpensesScreen>
    with TickerProviderStateMixin {
  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);
  static const kFormBg = Color(0xFFF3F2FF);
  static const kAccentPurple = Color(0xFF5E5F92);

  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  String _selectedCategory = 'Other';
  List<String> _savingsGoals = [];
  String _selectedSavingsGoal = '';
  bool _lockSelectedCategoryForSave = false;

  // Validation errors (field key -> error message)
  final Map<String, String?> _fieldErrors = {};
  // AI suggestion - show when we have a suggestion different from current
  String? _aiSuggestedCategory;
  bool _userOverrodeCategory = false;

  // Voice (push-to-talk: hold button, release to process)
  bool isListening = false;
  String _voiceStatusTitle = 'Listening…';
  String _voiceStatusSubtitle = 'Hold the button, speak, then release';
  Completer<void>? _voiceReleaseCompleter;
  bool _voiceUserCancelled = false;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _dateController.text = _formatDate(_selectedDate);
    _titleController.addListener(_onTitleOrDescriptionChanged);
    _notesController.addListener(_onTitleOrDescriptionChanged);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadSavingsCategories();
    });
  }

  @override
  void dispose() {
    _titleController.removeListener(_onTitleOrDescriptionChanged);
    _notesController.removeListener(_onTitleOrDescriptionChanged);
    _dateController.dispose();
    _titleController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _onTitleOrDescriptionChanged() {
    final suggested = CategorySuggesterService.instance.suggestCategory(
      _notesController.text.trim(),
      _titleController.text.trim(),
    );
    setState(() {
      _aiSuggestedCategory = suggested;
    });
  }

  void _applyAiSuggestion() {
    if (_aiSuggestedCategory != null) {
      setState(() {
        _selectedCategory = _aiSuggestedCategory!;
        _userOverrodeCategory = false;
        _lockSelectedCategoryForSave = true;
      });
    }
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
      final result = await HybridVoiceExpenseService.instance
          .captureAndParseExpensePushToTalk(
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
        _showSnack('Could not understand voice input. Please try again.');
        return;
      }

      setState(() {
        _voiceStatusTitle = result.usedWhisperFallback
            ? 'Refining with AI…'
            : 'Processing…';
        _voiceStatusSubtitle = result.transcript;
      });

      if (!result.isValid) {
        setState(() => isListening = false);
        _showSnack('Could not extract amount/category. Please try again.');
        return;
      }

      final reviewed = await _showVoiceReviewDialog(result);
      if (!mounted) return;

      if (reviewed == null) {
        setState(() => isListening = false);
        return;
      }

      setState(() {
        _amountController.text = reviewed.amount.toStringAsFixed(2);
        _titleController.text = reviewed.title;
        _notesController.text = reviewed.notes;
        _selectedCategory = reviewed.category;
        _aiSuggestedCategory =
            result.aiSuggestedCategory ?? result.category ?? reviewed.category;
        _userOverrodeCategory = true;
        _lockSelectedCategoryForSave = true;
        if (_selectedCategory == 'Savings' &&
            _selectedSavingsGoal.isEmpty &&
            _savingsGoals.isNotEmpty) {
          _selectedSavingsGoal = _savingsGoals.first;
        }
        isListening = false;
      });
      _showSnack('Voice details ready to review. Tap Save when you are ready.');
    } finally {
      _voiceReleaseCompleter = null;
      if (mounted && isListening) {
        setState(() => isListening = false);
      }
    }
  }

  Future<_VoiceReviewDialogResult?> _showVoiceReviewDialog(
    VoiceExpenseParseResult result,
  ) {
    return showDialog<_VoiceReviewDialogResult>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _VoiceReviewDialog(
          transcript: result.transcript,
          initialAmount: result.amount?.toStringAsFixed(2) ?? '',
          initialTitle: result.title,
          initialNotes: result.note ?? result.transcript,
          aiSuggestedCategory: result.aiSuggestedCategory ?? result.category,
          suggestionConfidence: result.suggestionConfidence,
          usedModelSuggestion: result.usedModelSuggestion,
          initialCategory:
              result.category != null &&
                  TransactionService.categories.contains(result.category)
              ? result.category!
              : _selectedCategory,
        );
      },
    );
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
            dialogTheme: const DialogThemeData(backgroundColor: kFormBg),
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
    const months = [
      "January",
      "February",
      "March",
      "April",
      "May",
      "June",
      "July",
      "August",
      "September",
      "October",
      "November",
      "December",
    ];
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

          // 2. BACKGROUND BUBBLES
          _buildAnimatedBubble(
            left: -329,
            top: -446,
            size: 700,
            colors: [kDeepBlue, const Color(0xFF3A3CB2)],
          ),
          _buildAnimatedBubble(
            left: -225,
            top: -342,
            size: 492,
            colors: [const Color(0xFF9599D3), const Color(0xFF444993)],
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
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 30,
                        vertical: 40,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ENTRY METHODS ROW
                          _fadeIn(
                            delay: 100,
                            child: Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 130,
                                    child: _buildActionBtn(
                                      label: "Scan Receipt",
                                      icon: Icons.document_scanner_outlined,
                                      onTap: () async {
                                      final result =
                                          await Navigator.push<
                                            ReceiptCaptureResult?
                                          >(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  const OcrScreen(),
                                            ),
                                          );
                                      if (!mounted || result == null) return;
                                      setState(() {
                                        _amountController.text = result.amount
                                            .toStringAsFixed(2);
                                        if (result.title != null &&
                                            result.title!.isNotEmpty) {
                                          _titleController.text = result.title!;
                                        }
                                        if (result.notes != null &&
                                            result.notes!.isNotEmpty) {
                                          _notesController.text = result.notes!;
                                        }
                                        if (result.suggestedCategory != null &&
                                            TransactionService.categories
                                                .contains(
                                                  result.suggestedCategory,
                                                )) {
                                          _selectedCategory =
                                              result.suggestedCategory!;
                                          _userOverrodeCategory = false;
                                          _lockSelectedCategoryForSave = true;
                                          if (_selectedCategory == 'Savings' &&
                                              _selectedSavingsGoal.isEmpty &&
                                              _savingsGoals.isNotEmpty) {
                                            _selectedSavingsGoal =
                                                _savingsGoals.first;
                                          }
                                        } else {
                                          _selectedCategory = 'Other';
                                          _userOverrodeCategory = false;
                                          _lockSelectedCategoryForSave = false;
                                        }
                                      });
                                    },
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 15),
                                Expanded(
                                  child: SizedBox(
                                    height: 130,
                                    child: Listener(
                                      behavior: HitTestBehavior.opaque,
                                      onPointerDown: _onVoicePointerDown,
                                      onPointerUp: _onVoicePointerUp,
                                      onPointerCancel: _onVoicePointerCancel,
                                      child: _buildVoicePushActionTile(),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 35),
                          _buildInputField(
                            "Date",
                            "Select date",
                            suffixIcon: Icons.calendar_month,
                            controller: _dateController,
                            readOnly: true,
                            onTap: _selectDate,
                          ),
                          const SizedBox(height: 25),
                          _buildCategoryDropdown(),
                          if (_aiSuggestedCategory != null &&
                              _aiSuggestedCategory != _selectedCategory) ...[
                            const SizedBox(height: 8),
                            GestureDetector(
                              onTap: _applyAiSuggestion,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: kTealGreen.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: kTealGreen.withValues(alpha: 0.4),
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
                                    Text(
                                      "AI suggests: $_aiSuggestedCategory",
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: FinwiseTheme.textPrimary(
                                          context,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      "Tap to apply",
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        color: FinwiseTheme.textPrimary(
                                          context,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          if (_selectedCategory == 'Savings') ...[
                            const SizedBox(height: 25),
                            _buildSavingsGoalDropdown(),
                          ],
                          const SizedBox(height: 25),
                          _buildInputField(
                            _selectedCategory == 'Savings'
                                ? "Amount to Save"
                                : "Amount",
                            "Rs 0.00",
                            controller: _amountController,
                            errorText: _fieldErrors['amount'],
                          ),
                          const SizedBox(height: 25),
                          _buildInputField(
                            _selectedCategory == 'Savings'
                                ? "Savings Description"
                                : "Expense Title",
                            _selectedCategory == 'Savings'
                                ? "e.g., Cash deposit"
                                : "Dinner",
                            controller: _titleController,
                            errorText: _fieldErrors['title'],
                          ),
                          const SizedBox(height: 25),
                          _buildInputField(
                            "Enter Message",
                            "",
                            isTextArea: true,
                            controller: _notesController,
                            errorText: _fieldErrors['description'],
                          ),
                          const SizedBox(height: 40),

                          if (_fieldErrors.isNotEmpty) ...[
                            Container(
                              margin: const EdgeInsets.only(bottom: 16),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.red.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.red.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.error_outline,
                                    color: Colors.red,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      "Please fix the errors above.",
                                      style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        color: Colors.red.shade800,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          Center(
                            child: ElevatedButton(
                              onPressed: () async {
                                HapticFeedback.mediumImpact();
                                await _saveExpense();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: FinwiseTheme.isDark(context)
                                    ? kTealGreen
                                    : Colors.white,
                                foregroundColor: FinwiseTheme.isDark(context)
                                    ? const Color(0xFF052224)
                                    : FinwiseTheme.textPrimary(context),
                                minimumSize: const Size(200, 50),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(25),
                                ),
                                elevation: 2,
                              ),
                              child: Text(
                                "Save",
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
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

          // Listening overlay
          if (isListening) _buildListeningOverlay(),
        ],
      ),
    );
  }

  // CUSTOM WIDGETS

  Color _actionTileBackground(BuildContext context) {
    if (FinwiseTheme.isDark(context)) {
      return const Color(0xFF2B3250);
    }
    return kAccentPurple.withValues(alpha: 0.1);
  }

  Color _actionTileBorder(BuildContext context) {
    if (FinwiseTheme.isDark(context)) {
      return const Color(0xFF7583B6);
    }
    return kAccentPurple.withValues(alpha: 0.2);
  }

  Color _actionTilePrimaryText(BuildContext context) {
    if (FinwiseTheme.isDark(context)) {
      return const Color(0xFFF7F8FF);
    }
    return kAccentPurple;
  }

  Color _actionTileSecondaryText(BuildContext context) {
    if (FinwiseTheme.isDark(context)) {
      return const Color(0xFFD6DDF3);
    }
    return kAccentPurple.withValues(alpha: 0.75);
  }

  Widget _buildActionBtn({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15),
        decoration: BoxDecoration(
          color: _actionTileBackground(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _actionTileBorder(context)),
        ),
        child: Column(
          children: [
            Icon(icon, color: _actionTilePrimaryText(context), size: 24),
            const SizedBox(height: 8),
            Text(
              label,
              style: GoogleFonts.poppins(
                color: _actionTilePrimaryText(context),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVoicePushActionTile() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 15),
      decoration: BoxDecoration(
        color: _actionTileBackground(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _actionTileBorder(context)),
      ),
      child: Column(
        children: [
          Icon(
            Icons.mic_none_rounded,
            color: _actionTilePrimaryText(context),
            size: 24,
          ),
          const SizedBox(height: 8),
          Text(
            'Push to speak',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              color: _actionTilePrimaryText(context),
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Hold, then release',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              color: _actionTileSecondaryText(context),
              fontWeight: FontWeight.w500,
              fontSize: 11,
            ),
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
          Text(
            _voiceStatusTitle,
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              _voiceStatusSubtitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(color: Colors.white70, fontSize: 14),
            ),
          ),
          const SizedBox(height: 50),
          TextButton(
            onPressed: () {
              _voiceUserCancelled = true;
              _signalVoiceRelease();
            },
            child: Text(
              "Cancel",
              style: GoogleFonts.poppins(color: Colors.redAccent, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField(
    String label,
    String placeholder, {
    IconData? suffixIcon,
    bool isTextArea = false,
    TextEditingController? controller,
    bool readOnly = false,
    VoidCallback? onTap,
    String? errorText,
  }) {
    final hasError = errorText != null && errorText.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: hasError
                ? Colors.red
                : FinwiseTheme.textPrimary(context).withValues(alpha: 0.8),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
          decoration: BoxDecoration(
            color: FinwiseTheme.cardOnForm(context),
            borderRadius: BorderRadius.circular(20),
            border: hasError ? Border.all(color: Colors.red, width: 1.5) : null,
          ),
          child: TextField(
            controller: controller,
            maxLines: isTextArea ? 5 : 1,
            readOnly: readOnly,
            onTap: onTap,
            style: GoogleFonts.poppins(
              color: FinwiseTheme.textPrimary(context),
              fontSize: 15,
            ),
            decoration: InputDecoration(
              hintText: placeholder,
              hintStyle: GoogleFonts.poppins(
                color: FinwiseTheme.textSecondary(context),
                fontSize: 14,
              ),
              border: InputBorder.none,
              suffixIcon: suffixIcon != null
                  ? Icon(suffixIcon, color: kAccentPurple, size: 20)
                  : null,
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 6),
          Text(
            errorText,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Colors.red,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCategoryDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Category",
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: FinwiseTheme.textPrimary(context).withValues(alpha: 0.8),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
          decoration: BoxDecoration(
            color: FinwiseTheme.cardOnForm(context),
            borderRadius: BorderRadius.circular(20),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedCategory,
              isExpanded: true,
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: kAccentPurple,
              ),
              style: GoogleFonts.poppins(
                color: FinwiseTheme.textPrimary(context),
                fontSize: 15,
              ),
              items: TransactionService.categories
                  .map(
                    (category) => DropdownMenuItem<String>(
                      value: category,
                      child: Text(category),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  _selectedCategory = value;
                  _userOverrodeCategory = true;
                  _lockSelectedCategoryForSave = true;
                  if (_selectedCategory == 'Savings' &&
                      _selectedSavingsGoal.isEmpty &&
                      _savingsGoals.isNotEmpty) {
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

  Future<void> _loadSavingsCategories() async {
    final auth = AuthScope.of(context);
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      return;
    }

    final categories = await SavingsService.instance.getAllSavingsCategories(
      email,
    );
    if (!mounted) return;

    final categoryNames = categories.map((c) => c['name'] as String).toList();
    setState(() {
      _savingsGoals = categoryNames;
      if (_savingsGoals.isNotEmpty && _selectedSavingsGoal.isEmpty) {
        _selectedSavingsGoal = _savingsGoals.first;
      }
    });
  }

  Widget _buildSavingsGoalDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Savings Goal",
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: FinwiseTheme.textPrimary(context).withValues(alpha: 0.8),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
          decoration: BoxDecoration(
            color: FinwiseTheme.cardOnForm(context),
            borderRadius: BorderRadius.circular(20),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _savingsGoals.contains(_selectedSavingsGoal)
                  ? _selectedSavingsGoal
                  : (_savingsGoals.isNotEmpty ? _savingsGoals.first : null),
              isExpanded: true,
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: kAccentPurple,
              ),
              style: GoogleFonts.poppins(
                color: FinwiseTheme.textPrimary(context),
                fontSize: 15,
              ),
              items: _savingsGoals
                  .map(
                    (goal) => DropdownMenuItem<String>(
                      value: goal,
                      child: Text(goal),
                    ),
                  )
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

  bool _validateForm() {
    final errors = <String, String?>{};
    final title = _titleController.text.trim();
    final rawAmount = _amountController.text.trim().replaceAll(',', '');
    final cleanedAmount = rawAmount
        .replaceAll(RegExp(r'rs', caseSensitive: false), '')
        .replaceAll(r'$', '')
        .trim();
    final parsed = double.tryParse(cleanedAmount);

    // Title is optional for Savings (we'll use category name if empty)
    if (title.isEmpty && _selectedCategory != 'Savings') {
      errors['title'] = 'Please enter a description for the expense.';
    }
    if (rawAmount.isEmpty) {
      errors['amount'] = 'Please enter the amount.';
    } else if (parsed == null || parsed <= 0) {
      errors['amount'] = 'Please enter a valid amount greater than 0.';
    }
    // Date is always valid when using picker; no error needed

    setState(() {
      _fieldErrors.clear();
      _fieldErrors.addAll(errors);
    });
    return errors.isEmpty;
  }

  Future<void> _saveExpense({bool autoCapturedVoice = false}) async {
    final auth = AuthScope.of(context);
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) return;

    if (!_validateForm()) return;

    final title = _titleController.text.trim();
    final rawAmount = _amountController.text.trim().replaceAll(',', '');
    final notes = _notesController.text.trim();
    final cleanedAmount = rawAmount
        .replaceAll(RegExp(r'rs', caseSensitive: false), '')
        .replaceAll(r'$', '')
        .trim();
    final parsed = double.tryParse(cleanedAmount) ?? 0.0;

    // Preserve any category that came from OCR, voice parsing, or explicit user
    // selection. Only auto-categorize when the category has not been locked in.
    String category = _selectedCategory;
    if (!_lockSelectedCategoryForSave &&
        !_userOverrodeCategory &&
        category != 'Savings') {
      final aiSuggestion = await AiTransactionCategoryService.instance
          .suggestCategory(
            merchant: title,
            title: title,
            description: notes,
            rawText: '$title $notes'.trim(),
            amount: parsed,
            source: 'manual',
            preferMerchantOnly: false,
          );
      final suggested =
          aiSuggestion?.category ??
          CategorySuggesterService.instance.suggestCategory(notes, title);
      if (suggested != null) category = suggested;
    }

    // If Savings is selected, use the savings goal as the category
    if (category == 'Savings') {
      category = _selectedSavingsGoal;
    }

    final now = DateTime.now();
    final dateTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      now.hour,
      now.minute,
    );

    // Both savings and expenses are stored as negative (reduce balance and count as expenses)
    final amount = -parsed.abs();

    final entry = TransactionEntry(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title.isEmpty ? category : title,
      category: category,
      savingsGoal: null,
      amount: amount,
      dateTime: dateTime,
      description: notes.isEmpty ? null : notes,
    );

    await TransactionService.instance.addForUser(email, entry);
    final budget = await BudgetService.instance.loadForUser(email);
    if (budget != null && budget.allocations.containsKey(category)) {
      final existing = budget.allocations[category]!;
      final updated = Map<String, double>.from(budget.allocations);
      updated[category] = existing - parsed.abs();
      final newBudget = budget.copyWith(allocations: updated);
      await BudgetService.instance.saveForUser(email, newBudget);
    }

    if (!mounted) return;
    if (autoCapturedVoice) {
      _showSnack('Voice expense saved to $category.');
    }
    Navigator.pop(context, true);
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message, style: GoogleFonts.poppins())),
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
          Text(
            "Add Expenses",
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Icon(Icons.notifications_none, color: Colors.white, size: 22),
        ],
      ),
    );
  }

  Widget _fadeIn({required Widget child, int delay = 0}) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 800),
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
        opacity: 0.4,
        child: Container(
          width: size,
          height: size,
          decoration: const ShapeDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF191A4C), Color(0xFF3A3CB2)],
            ),
            shape: OvalBorder(),
          ),
        ),
      ),
    );
  }
}

class _VoiceReviewDialogResult {
  final double amount;
  final String title;
  final String notes;
  final String category;

  const _VoiceReviewDialogResult({
    required this.amount,
    required this.title,
    required this.notes,
    required this.category,
  });
}

class _VoiceReviewDialog extends StatefulWidget {
  const _VoiceReviewDialog({
    required this.transcript,
    required this.initialAmount,
    required this.initialTitle,
    required this.initialNotes,
    required this.initialCategory,
    required this.aiSuggestedCategory,
    required this.suggestionConfidence,
    required this.usedModelSuggestion,
  });

  final String transcript;
  final String initialAmount;
  final String initialTitle;
  final String initialNotes;
  final String initialCategory;
  final String? aiSuggestedCategory;
  final double? suggestionConfidence;
  final bool usedModelSuggestion;

  @override
  State<_VoiceReviewDialog> createState() => _VoiceReviewDialogState();
}

class _VoiceReviewDialogState extends State<_VoiceReviewDialog> {
  late final TextEditingController _amountController;
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  late String _selectedCategory;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(text: widget.initialAmount);
    _titleController = TextEditingController(text: widget.initialTitle);
    _notesController = TextEditingController(text: widget.initialNotes);
    _selectedCategory = widget.initialCategory;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _apply() {
    final raw = _amountController.text.trim().replaceAll(',', '');
    final cleaned = raw
        .replaceAll(RegExp(r'rs', caseSensitive: false), '')
        .replaceAll(r'$', '')
        .trim();
    final value = double.tryParse(cleaned);
    if (value == null || value <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount greater than 0.')),
      );
      return;
    }

    Navigator.of(context).pop(
      _VoiceReviewDialogResult(
        amount: value,
        title: _titleController.text.trim(),
        notes: _notesController.text.trim(),
        category: _selectedCategory,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLowConfidence =
        ((widget.aiSuggestedCategory == 'Other' ||
            widget.aiSuggestedCategory == 'Miscellaneous') &&
        (widget.suggestionConfidence ?? 1.0) < 0.40);

    return AlertDialog(
      backgroundColor: FinwiseTheme.cardOnForm(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Text(
        'Review voice entry',
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w700,
          color: FinwiseTheme.textPrimary(context),
        ),
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Check the parsed details before saving. You can still make more changes on the expense form afterward.',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: FinwiseTheme.textSecondary(context),
                ),
              ),
              if (widget.aiSuggestedCategory != null) ...[
                const SizedBox(height: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Opacity(
                      opacity: isLowConfidence ? 0.6 : 1.0,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF00D09E,
                          ).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(
                              0xFF00D09E,
                            ).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                widget.usedModelSuggestion
                                    ? 'Suggested Category: ${widget.aiSuggestedCategory}${widget.suggestionConfidence != null ? ' (${(widget.suggestionConfidence! * 100).round()}%)' : ''}'
                                    : 'Suggested Category: ${widget.aiSuggestedCategory}',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: FinwiseTheme.textPrimary(context),
                                ),
                              ),
                            ),
                            if (isLowConfidence) ...[
                              const SizedBox(width: 8),
                              Icon(
                                Icons.edit,
                                size: 14,
                                color: FinwiseTheme.textSecondary(context),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (isLowConfidence) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Low confidence — please verify',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: FinwiseTheme.formBg(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  widget.transcript,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: FinwiseTheme.textPrimary(context),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Amount (Rs)',
                  labelStyle: GoogleFonts.poppins(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _selectedCategory,
                items: TransactionService.categories
                    .map(
                      (category) => DropdownMenuItem<String>(
                        value: category,
                        child: Text(category),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _selectedCategory = value);
                },
                decoration: InputDecoration(
                  labelText: 'Category',
                  labelStyle: GoogleFonts.poppins(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: 'Title',
                  hintText: 'e.g. Grocery run',
                  labelStyle: GoogleFonts.poppins(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notesController,
                minLines: 3,
                maxLines: 6,
                decoration: InputDecoration(
                  labelText: 'Notes',
                  labelStyle: GoogleFonts.poppins(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancel', style: GoogleFonts.poppins()),
        ),
        ElevatedButton(
          onPressed: _apply,
          child: Text('Use these details', style: GoogleFonts.poppins()),
        ),
      ],
    );
  }
}
