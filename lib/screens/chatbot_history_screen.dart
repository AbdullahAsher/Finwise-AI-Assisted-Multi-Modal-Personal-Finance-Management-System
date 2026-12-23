import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/finwise_theme.dart';

class HistoryEntry {
  final String id;
  final String query;
  final String dateTime;

  const HistoryEntry({
    required this.id,
    required this.query,
    required this.dateTime,
  });
}

class ChatbotHistoryScreen extends StatefulWidget {
  final List<HistoryEntry> historyItems;

  const ChatbotHistoryScreen({
    super.key,
    this.historyItems = const [],
  });

  @override
  State<ChatbotHistoryScreen> createState() => _ChatbotHistoryScreenState();
}

class _ChatbotHistoryScreenState extends State<ChatbotHistoryScreen> {
  static const kDeepBlue = Color(0xFF191A4C);
  static const kCardBg = Color(0xFFEBE9FF);
  late final List<HistoryEntry> _historyItems;

  @override
  void initState() {
    super.initState();
    _historyItems = List<HistoryEntry>.from(widget.historyItems);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kDeepBlue,
      body: Stack(
        children: [
          _buildBackgroundBubble(left: -329, top: -446, size: 700),
          _buildBackgroundBubble(left: -225, top: -342, size: 492),
          SafeArea(
            child: Column(
              children: [
                _buildHeader(context),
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
                    child: _historyItems.isEmpty
                        ? Center(
                            child: Text(
                              "No chatbot history yet",
                              style: GoogleFonts.poppins(
                                color: Colors.grey.shade700,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.only(top: 30, left: 20, right: 20, bottom: 20),
                            itemCount: _historyItems.length,
                            itemBuilder: (context, index) {
                              final item = _historyItems[index];
                              return Dismissible(
                                key: Key(item.id),
                                direction: DismissDirection.startToEnd,
                                background: Container(
                                  margin: const EdgeInsets.only(bottom: 15),
                                  padding: const EdgeInsets.symmetric(horizontal: 20),
                                  alignment: Alignment.centerLeft,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFF8585),
                                    borderRadius: BorderRadius.circular(25),
                                  ),
                                  child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 28),
                                ),
                                confirmDismiss: (_) async {
                                  final shouldDelete = await _showDeleteDialog(item.query);
                                  if (shouldDelete != true) {
                                    return false;
                                  }
                                  setState(() {
                                    _historyItems.removeAt(index);
                                  });
                                  return true;
                                },
                                child: _buildHistoryCard(item),
                              );
                            },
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

  Widget _buildHeader(BuildContext context) {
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
            "History",
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Spacer(),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _buildHistoryCard(HistoryEntry item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: kCardBg,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.query,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    color: FinwiseTheme.textPrimary(context),
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  item.dateTime,
                  style: GoogleFonts.poppins(
                    color: Colors.grey.shade600,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Icon(Icons.arrow_forward_ios, color: FinwiseTheme.textPrimary(context), size: 18),
        ],
      ),
    );
  }

  Future<bool?> _showDeleteDialog(String query) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: FinwiseTheme.cardOnForm(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        title: Text(
          "Delete History",
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            color: FinwiseTheme.textPrimary(context),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        content: Text(
          "Are you sure you want to delete '$query'?",
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            color: FinwiseTheme.textPrimary(context).withOpacity(0.7),
            fontSize: 13,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text("Cancel", style: GoogleFonts.poppins(color: FinwiseTheme.textPrimary(context))),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Delete", style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
  }

  Widget _buildBackgroundBubble({required double left, required double top, required double size}) {
    return Positioned(
      left: left,
      top: top,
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
    );
  }
}
