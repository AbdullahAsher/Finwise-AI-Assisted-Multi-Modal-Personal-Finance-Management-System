import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/finwise_theme.dart';
import '../models/receipt_capture_result.dart';
import '../services/receipt_ocr_service.dart';
import 'custom_nav_bar.dart';
import 'custom_chatbot_fab.dart';

/// Capture a receipt photo, run on-device text recognition (ML Kit), then confirm amount/title.
class OcrScreen extends StatefulWidget {
  const OcrScreen({super.key});

  @override
  State<OcrScreen> createState() => _OcrScreenState();
}

class _OcrScreenState extends State<OcrScreen> {
  static const kAccentPurple = Color(0xFF5E5F92);

  final ImagePicker _imagePicker = ImagePicker();
  File? _receiptImage;
  bool _ocrBusy = false;

  Future<void> _pickReceiptImage(ImageSource source) async {
    final picked = await _imagePicker.pickImage(
      source: source,
      maxWidth: 2000,
      imageQuality: 88,
    );

    if (picked == null) {
      return;
    }

    setState(() {
      _receiptImage = File(picked.path);
    });
  }

  void _showImageSourceSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: FinwiseTheme.cardOnForm(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Receipt image',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Camera'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickReceiptImage(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Gallery'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickReceiptImage(ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _onContinuePressed() async {
    HapticFeedback.mediumImpact();
    final navigator = Navigator.of(context);
    if (_receiptImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Add a receipt photo first.',
            style: GoogleFonts.poppins(),
          ),
        ),
      );
      return;
    }

    setState(() => _ocrBusy = true);
    ReceiptOcrExtraction extraction;
    try {
      extraction = await ReceiptOcrService.instance
          .extractFromImageFile(_receiptImage!.path)
          .timeout(const Duration(seconds: 90));
    } on TimeoutException {
      extraction = const ReceiptOcrExtraction(fullText: '', lines: []);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Scanning took too long. Try a smaller photo or lower resolution, or enter the amount manually.',
              style: GoogleFonts.poppins(),
            ),
          ),
        );
      }
    } catch (_) {
      extraction = const ReceiptOcrExtraction(fullText: '', lines: []);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not read the image. You can still enter the amount manually.',
              style: GoogleFonts.poppins(),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _ocrBusy = false);
    }

    if (!mounted) return;

    if (!extraction.hasText) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'No text detected. Use a sharper, well-lit photo, or enter the amount manually.',
            style: GoogleFonts.poppins(),
          ),
        ),
      );
    }

    // Let the busy overlay remove from the tree before pushing a route; avoids
    // Provider/InheritedWidget dependent mismatches with the dialog subtree.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;

    final extractedNotes = extraction.cleanText.isNotEmpty
        ? extraction.cleanText
        : extraction.fullText;
    final notesSnippet = extractedNotes.length > 450
        ? '${extractedNotes.substring(0, 450)}…'
        : extractedNotes;

    final autoNote = extraction.suggestedAmount != null
        ? 'Amount pre-filled from on-device scan. Adjust if it looks wrong.'
        : 'No clear total found — enter the amount from your receipt.';

    final result = await showDialog<_ReceiptDialogResult>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _ReceiptDetailsDialog(
          autoNote: autoNote,
          initialAmount:
              extraction.suggestedAmount != null &&
                  extraction.suggestedAmount! > 0
              ? extraction.suggestedAmount!.toStringAsFixed(2)
              : '',
          initialTitle: extraction.suggestedTitle ?? '',
          initialNotes: notesSnippet.isNotEmpty
              ? 'Receipt items:\n$notesSnippet'
              : '',
        );
      },
    );

    if (result == null || !mounted) {
      return;
    }

    if (result.amount <= 0) {
      return;
    }

    navigator.pop(() {
      final backendResult = extraction.backendResult;
      final baseResult = backendResult != null
          ? ((extraction.rawMultiItems != null)
                ? ReceiptCaptureResult.fromGeminiMulti(backendResult)
                : ReceiptCaptureResult.fromGeminiSingle(backendResult))
          : ReceiptCaptureResult(
              amount: result.amount,
              title: result.title.isEmpty ? null : result.title,
              notes: result.notes.isEmpty ? null : result.notes,
              suggestedCategory: extraction.suggestedCategory,
            );

      return ReceiptCaptureResult(
        amount: result.amount,
        title: result.title.isEmpty ? baseResult.title : result.title,
        notes: result.notes.isEmpty ? null : result.notes,
        suggestedCategory: baseResult.suggestedCategory,
        confidence: baseResult.confidence,
        rawMultiItems: baseResult.rawMultiItems,
      );
    }());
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
          _buildAnimatedBubble(left: -329, top: -446, size: 700),
          _buildAnimatedBubble(left: -225, top: -342, size: 492),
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
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(60),
                        topRight: Radius.circular(60),
                      ),
                    ),
                    child: _fadeIn(
                      delay: 200,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          return SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 24, 20, 100),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: constraints.maxHeight - 124,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _buildScanPlaceholder(
                                    maxHeight: constraints.maxHeight * 0.48,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'We read text on your device (ML Kit) to suggest the total. You confirm before saving.',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: FinwiseTheme.textSecondary(
                                        context,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Tip: photos of a laptop/phone screen often scan poorly. Use a file export, printout, or hold the camera steady and fill the frame.',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      color: FinwiseTheme.textSecondary(
                                        context,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 32),
                                  ElevatedButton(
                                    onPressed: _ocrBusy
                                        ? null
                                        : _onContinuePressed,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor:
                                          FinwiseTheme.isDark(context)
                                          ? kAccentPurple
                                          : Colors.white,
                                      foregroundColor:
                                          FinwiseTheme.isDark(context)
                                          ? Colors.white
                                          : FinwiseTheme.textPrimary(context),
                                      minimumSize: const Size(220, 55),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(30),
                                      ),
                                      elevation: 4,
                                      shadowColor: kAccentPurple.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                    child: Text(
                                      _ocrBusy
                                          ? 'Reading receipt…'
                                          : 'Continue',
                                      style: GoogleFonts.poppins(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_ocrBusy)
            Positioned.fill(
              child: Material(
                color: Colors.black54,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(color: Colors.white),
                    const SizedBox(height: 16),
                    Text(
                      'Scanning receipt…',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildScanPlaceholder({double? maxHeight}) {
    final hasImage = _receiptImage != null;
    final screenHeight = MediaQuery.of(context).size.height;
    final placeholderHeight = maxHeight ?? screenHeight * 0.45;
    return Container(
      width: MediaQuery.of(context).size.width * 0.85,
      height: placeholderHeight.clamp(240.0, 420.0),
      decoration: BoxDecoration(
        color: Colors.grey.shade400,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: kAccentPurple.withValues(alpha: 0.5),
          width: 4,
        ),
        boxShadow: [
          BoxShadow(
            color: kAccentPurple.withValues(alpha: 0.2),
            blurRadius: 15,
            spreadRadius: 5,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            HapticFeedback.heavyImpact();
            _showImageSourceSheet();
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: hasImage
                ? Image.file(
                    _receiptImage!,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                  )
                : Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.add_a_photo_rounded,
                          size: 60,
                          color: Colors.white,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Tap to add receipt photo',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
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
          Text(
            'Receipt capture',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.receipt_long,
              color: Colors.white,
              size: 22,
            ),
          ),
        ],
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

  Widget _buildAnimatedBubble({
    required double left,
    required double top,
    required double size,
  }) {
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
          child: child,
        ),
        child: Opacity(
          opacity: 0.50,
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
      ),
    );
  }
}

class _ReceiptDialogResult {
  final double amount;
  final String title;
  final String notes;

  const _ReceiptDialogResult({
    required this.amount,
    required this.title,
    required this.notes,
  });
}

class _ReceiptDetailsDialog extends StatefulWidget {
  final String autoNote;
  final String initialAmount;
  final String initialTitle;
  final String initialNotes;

  const _ReceiptDetailsDialog({
    required this.autoNote,
    required this.initialAmount,
    required this.initialTitle,
    required this.initialNotes,
  });

  @override
  State<_ReceiptDetailsDialog> createState() => _ReceiptDetailsDialogState();
}

class _ReceiptDetailsDialogState extends State<_ReceiptDetailsDialog> {
  late final TextEditingController _amountController;
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(text: widget.initialAmount);
    _titleController = TextEditingController(text: widget.initialTitle);
    _notesController = TextEditingController(text: widget.initialNotes);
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
    final value = double.tryParse(raw);
    if (value == null || value <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount greater than 0.')),
      );
      return;
    }

    Navigator.of(context).pop(
      _ReceiptDialogResult(
        amount: value,
        title: _titleController.text.trim(),
        notes: _notesController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: FinwiseTheme.cardOnForm(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Text(
        'Receipt details',
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w700,
          color: FinwiseTheme.textPrimary(context),
        ),
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.of(context).size.height * 0.6,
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
                widget.autoNote,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: FinwiseTheme.textSecondary(context),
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
                maxLines: 5,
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
          child: Text(
            'Cancel',
            style: GoogleFonts.poppins(color: _OcrScreenState.kAccentPurple),
          ),
        ),
        FilledButton(
          onPressed: _apply,
          child: Text(
            'Apply',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
