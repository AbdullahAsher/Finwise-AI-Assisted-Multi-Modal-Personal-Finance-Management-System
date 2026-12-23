import 'package:flutter/material.dart';
import 'chatbot_screen.dart';

class CustomChatbotFAB extends StatelessWidget {
  const CustomChatbotFAB({super.key});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      backgroundColor: const Color(0xFF2F206C),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(50)),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const ChatbotScreen()),
        );
      },
      child: const Icon(Icons.chat_bubble_outline, color: Colors.white, size: 28),
    );
  }
}
