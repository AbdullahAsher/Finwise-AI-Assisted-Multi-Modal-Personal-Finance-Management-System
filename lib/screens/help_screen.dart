import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/finwise_theme.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.maybePop(context),
                        child: const Icon(Icons.arrow_back, color: Colors.white),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        'Help',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: FinwiseTheme.formBg(context),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(60),
                        topRight: Radius.circular(60),
                      ),
                    ),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
                      children: [
                        Text(
                          'Frequently asked',
                          style: GoogleFonts.poppins(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: FinwiseTheme.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 18),
                        _faq(
                          context,
                          q: 'How do I add an expense?',
                          a: 'Go to Dashboard or Transaction and tap "Add Expenses". Fill amount, title, and category.',
                        ),
                        _faq(
                          context,
                          q: 'How do I change theme?',
                          a: 'Open Profile > Setting > Appearance, then choose System, Light, or Dark.',
                        ),
                        _faq(
                          context,
                          q: 'How do I set budget?',
                          a: 'Open Transaction screen and tap "Allocate Budget". Enter monthly income and category allocations.',
                        ),
                        _faq(
                          context,
                          q: 'How do I use chatbot?',
                          a: 'Tap the chatbot button and ask a finance question. If Gemini is configured, you get AI responses.',
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: FinwiseTheme.cardOnForm(context),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            'Need more support? Email: support@finwise.app',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: FinwiseTheme.textSecondary(context),
                            ),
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
    );
  }

  Widget _faq(BuildContext context, {required String q, required String a}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: FinwiseTheme.cardOnForm(context),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(
          q,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            color: FinwiseTheme.textPrimary(context),
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              a,
              style: GoogleFonts.poppins(
                color: FinwiseTheme.textSecondary(context),
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
