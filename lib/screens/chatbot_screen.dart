import 'package:flutter/material.dart';
import '../theme/finwise_theme.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'chatbot_history_screen.dart';
import '../services/chatbot_assistant_service.dart';

class ChatMessage {
  final String text;
  final bool isUser;
  final String time;
  final XFile? image;

  ChatMessage({required this.text, required this.isUser, required this.time, this.image});
}

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> with TickerProviderStateMixin {

  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  late AnimationController _pulseController;
  bool isListening = false;
  
  // Colors shared from Dashboard
  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);
  static const kUserBubble = Color(0xFF2F206C);
  static const kBotBubble = Color(0xFF5E5F92);

  final List<ChatMessage> _messages = [];
  bool _isBotTyping = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _addWelcomeMessage();
  }

  Future<void> _addWelcomeMessage() async {
    final text = await ChatbotAssistantService.instance.replyToText(
      'hello',
      conversationHistory: _conversationHistory(),
    );
    if (!mounted) return;
    setState(() {
      _messages.add(ChatMessage(
        text: text,
        isUser: false,
        time: _nowTime(),
      ));
    });
  }

  String _nowTime() =>
      "${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}";

  Future<void> _pickImage() async {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return Container(
          decoration: BoxDecoration(
            color: FinwiseTheme.cardOnForm(context),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "Select Image Source",
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: FinwiseTheme.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildImageSourceOption(
                      icon: Icons.camera_alt,
                      label: "Camera",
                      onTap: () {
                        Navigator.pop(context);
                        _captureImage();
                      },
                    ),
                    _buildImageSourceOption(
                      icon: Icons.photo_library,
                      label: "Gallery",
                      onTap: () {
                        Navigator.pop(context);
                        _pickGalleryImage();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildImageSourceOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: kUserBubble,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: Colors.white, size: 40),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: FinwiseTheme.textPrimary(context),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _captureImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.camera,
      );

      if (image != null) {
        setState(() {
          _messages.add(ChatMessage(
            text: "📷 Image",
            isUser: true,
            time: _nowTime(),
            image: image,
          ));
        });
        _scrollToBottom();

        await _sendBotImageReply(image);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error capturing image: $e')),
      );
    }
  }

  Future<void> _pickGalleryImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
      );

      if (image != null) {
        setState(() {
          _messages.add(ChatMessage(
            text: "📷 Image",
            isUser: true,
            time: _nowTime(),
            image: image,
          ));
        });
        _scrollToBottom();

        await _sendBotImageReply(image);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking image: $e')),
      );
    }
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;
    
    final userText = _messageController.text.trim();
    setState(() {
      _messages.add(ChatMessage(
        text: userText,
        isUser: true,
        time: _nowTime(),
      ));
    });

    _messageController.clear();
    _scrollToBottom();
    await _sendBotTextReply(userText);
  }

  Future<void> _sendBotTextReply(String userText) async {
    if (!mounted) return;
    setState(() => _isBotTyping = true);
    final reply = await ChatbotAssistantService.instance.replyToText(
      userText,
      conversationHistory: _conversationHistory(),
    );
    if (!mounted) return;
    setState(() {
      _isBotTyping = false;
      _messages.add(ChatMessage(
        text: reply,
        isUser: false,
        time: _nowTime(),
      ));
    });
    _scrollToBottom();
  }

  Future<void> _sendBotImageReply(XFile image) async {
    if (!mounted) return;
    setState(() => _isBotTyping = true);
    try {
      final bytes = await image.readAsBytes();
      final reply = await ChatbotAssistantService.instance.replyToImage(
        imageBytes: bytes,
        mimeType: _mimeTypeForImagePath(image.path),
        userPrompt: 'Please read this receipt image and summarize key details.',
        conversationHistory: _conversationHistory(),
      );
      if (!mounted) return;
      setState(() {
        _isBotTyping = false;
        _messages.add(ChatMessage(
          text: reply,
          isUser: false,
          time: _nowTime(),
        ));
      });
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      setState(() => _isBotTyping = false);
      rethrow;
    }
  }

  String _mimeTypeForImagePath(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) {
      return 'image/png';
    }
    if (lower.endsWith('.webp')) {
      return 'image/webp';
    }
    if (lower.endsWith('.gif')) {
      return 'image/gif';
    }
    return 'image/jpeg';
  }

  List<Map<String, String>> _conversationHistory() {
    return _messages
        .where((m) => m.image == null && m.text.trim().isNotEmpty)
        .map((m) => {
              'role': m.isUser ? 'user' : 'assistant',
              'content': m.text,
            })
        .toList();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 300), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _startVoiceListening() {
    HapticFeedback.heavyImpact();
    setState(() => isListening = true);

    // Simulate listening for 3 seconds then stopping
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => isListening = false);
        // You would insert your Speech-to-Text result processing here
      }
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FinwiseTheme.gradientColors(context).first,
      body: Stack(
        children: [
          // Animated Background Bubbles
          _buildAnimatedBubble(left: -329, top: -446, size: 700),
          _buildAnimatedBubble(left: -225, top: -342, size: 492),

          SafeArea(
            child: Column(
              children: [
                _buildAppBar(context),
                const SizedBox(height: 10),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: FinwiseTheme.formBg(context),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(50),
                        topRight: Radius.circular(50),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(50),
                        topRight: Radius.circular(50),
                      ),
                      child: Column(
                        children: [
                          Expanded(
                            child: ListView.builder(
                              controller: _scrollController,
                              padding: const EdgeInsets.all(20),
                              itemCount: _messages.length + (_isBotTyping ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (_isBotTyping && index == _messages.length) {
                                  return _buildTypingBubble();
                                }
                                return _buildChatBubble(_messages[index]);
                              },
                            ),
                          ),
                          _buildInputArea(),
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

  Widget _buildAppBar(BuildContext context) {
    final historyItems = _messages
        .where((message) => message.isUser && message.image == null && message.text.trim().isNotEmpty)
        .toList()
        .reversed
        .map(
          (message) => HistoryEntry(
            id: '${message.time}-${message.text.hashCode}',
            query: message.text,
            dateTime: message.time,
          ),
        )
        .toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.maybePop(context),
          ),
          const Spacer(),
          Text(
            "Chatbot Assistant",
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Spacer(),
          CircleAvatar(
            backgroundColor: const Color(0xFF7B61FF),
            child: IconButton(
              icon: const Icon(Icons.access_time_filled, color: Colors.white, size: 20),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChatbotHistoryScreen(historyItems: historyItems),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 10),
        ],
      ),
    );
  }

  Widget _buildChatBubble(ChatMessage message) {
    bool isUser = message.isUser;
    return Column(
      crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Container(
          margin: EdgeInsets.only(
            top: 10,
            bottom: 5,
            left: isUser ? 50 : 0,
            right: isUser ? 0 : 50,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          decoration: BoxDecoration(
            color: isUser ? kUserBubble : kBotBubble,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 8,
                offset: const Offset(0, 4),
              )
            ],
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(30),
              topRight: const Radius.circular(30),
              bottomLeft: Radius.circular(isUser ? 30 : 5),
              bottomRight: Radius.circular(isUser ? 5 : 30),
            ),
          ),
          child: message.image != null
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: Image.file(
                    File(message.image!.path),
                    width: 200,
                    height: 200,
                    fit: BoxFit.cover,
                  ),
                )
              : Text(
                  message.text,
                  style: GoogleFonts.poppins(color: Colors.white, fontSize: 14),
                ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Text(
            message.time,
            style: GoogleFonts.poppins(color: FinwiseTheme.textSecondary(context), fontSize: 10),
          ),
        ),
      ],
    );
  }

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
      color: FinwiseTheme.cardOnForm(context),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              color: kBotBubble,
              borderRadius: BorderRadius.circular(10),
            ),
            child: IconButton(
              icon: const Icon(Icons.camera_alt_outlined, color: Colors.white),
              onPressed: _pickImage,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _messageController,
              style: GoogleFonts.poppins(color: FinwiseTheme.textPrimary(context), fontSize: 14),
              decoration: InputDecoration(
                hintText: "Write Here...",
                hintStyle: GoogleFonts.poppins(color: FinwiseTheme.textSecondary(context), fontSize: 14),
                filled: true,
                fillColor: FinwiseTheme.formBg(context),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              ),
            ),
          ),
          const SizedBox(width: 10),
          CircleAvatar(
            backgroundColor: kBotBubble,
            child: IconButton(
              icon: const Icon(Icons.mic, color: Colors.white),
              onPressed: _startVoiceListening,
            ),
          ),
          const SizedBox(width: 5),
          CircleAvatar(
            backgroundColor: kUserBubble,
            child: IconButton(
              icon: const Icon(Icons.send, color: Colors.white, size: 20),
              onPressed: () {
                _sendMessage();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypingBubble() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 10, bottom: 5, right: 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          decoration: BoxDecoration(
            color: kBotBubble,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(30),
              topRight: Radius.circular(30),
              bottomLeft: Radius.circular(5),
              bottomRight: Radius.circular(30),
            ),
          ),
          child: Text(
            'Typing...',
            style: GoogleFonts.poppins(color: Colors.white70, fontSize: 14),
          ),
        ),
      ],
    );
  }

  Widget _buildListeningOverlay() {
    return Container(
      color: kDeepBlue.withOpacity(0.85),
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
                color: kTealGreen.withOpacity(0.2),
                shape: BoxShape.circle,
                border: Border.all(color: kTealGreen, width: 2),
              ),
              child: const Icon(Icons.mic, color: kTealGreen, size: 60),
            ),
          ),
          const SizedBox(height: 30),
          Text("Listening...", style: GoogleFonts.poppins(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Text("Try saying something...", style: GoogleFonts.poppins(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 50),
          TextButton(
            onPressed: () => setState(() => isListening = false),
            child: Text("Cancel", style: GoogleFonts.poppins(color: Colors.redAccent, fontSize: 16)),
          )
        ],
      ),
    );
  }

  Widget _buildAnimatedBubble({required double left, required double top, required double size}) {
    return Positioned(
      left: left,
      top: top,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 1500),
        curve: Curves.elasticOut,
        builder: (context, value, child) => Transform.scale(scale: value, alignment: Alignment.center, child: child),
        child: Opacity(
          opacity: 0.15,
          child: Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Color(0xFF191A4C), Color(0xFF3A3CB2)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
