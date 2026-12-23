import 'package:flutter/material.dart';
import '../theme/finwise_theme.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../services/savings_service.dart';

class EditSavingsCategoryScreen extends StatefulWidget {
  final Map<String, dynamic> category;

  const EditSavingsCategoryScreen({super.key, required this.category});

  @override
  State<EditSavingsCategoryScreen> createState() => _EditSavingsCategoryScreenState();
}

class _EditSavingsCategoryScreenState extends State<EditSavingsCategoryScreen> {
  static const kDeepBlue = Color(0xFF191A4C);
  static const kTealGreen = Color(0xFF00D09E);
  static const kFormBg = Color(0xFFF3F2FF);
  static const kCategoryColor = Color(0xFF81C9CC);

  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  late TextEditingController _goalController;
  late IconData _selectedIcon;

  final List<IconData> _icons = [
    Icons.flight_takeoff_rounded,
    Icons.vpn_key_outlined,
    Icons.directions_car_filled_rounded,
    Icons.favorite_border_rounded,
    Icons.school_rounded,
    Icons.sports_basketball_rounded,
    Icons.shopping_cart_rounded,
    Icons.apartment_rounded,
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.category['name'] as String);
    _descriptionController = TextEditingController(text: (widget.category['description'] as String?) ?? '');
    _goalController = TextEditingController(text: (widget.category['goal'] as double?)?.toString() ?? '0');
    _selectedIcon = _getIconFromName(widget.category['icon'] as String);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _goalController.dispose();
    super.dispose();
  }

  IconData _getIconFromName(String iconName) {
    switch (iconName) {
      case 'flight_takeoff_rounded':
        return Icons.flight_takeoff_rounded;
      case 'vpn_key_outlined':
        return Icons.vpn_key_outlined;
      case 'directions_car_filled_rounded':
        return Icons.directions_car_filled_rounded;
      case 'favorite_border_rounded':
        return Icons.favorite_border_rounded;
      case 'school_rounded':
        return Icons.school_rounded;
      case 'sports_basketball_rounded':
        return Icons.sports_basketball_rounded;
      case 'shopping_cart_rounded':
        return Icons.shopping_cart_rounded;
      case 'apartment_rounded':
        return Icons.apartment_rounded;
      default:
        return Icons.flight_takeoff_rounded;
    }
  }

  Future<void> _saveCategory() async {
    if (_nameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a category name')),
      );
      return;
    }

    final auth = AuthScope.of(context);
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) return;

    final iconName = _getIconName(_selectedIcon);
    final goal = double.tryParse(_goalController.text) ?? 0.0;

    await SavingsService.instance.updateSavingsCategory(
      email,
      widget.category['name'] as String,
      _nameController.text,
      iconName,
      goal,
      _descriptionController.text,
    );

    if (!mounted) return;
    Navigator.pop(context, true);
  }

  String _getIconName(IconData icon) {
    final switch_value = icon.codePoint;
    switch (switch_value) {
      case 0xf1b6:
        return 'flight_takeoff_rounded';
      case 0xe0ca:
        return 'vpn_key_outlined';
      case 0xf047:
        return 'directions_car_filled_rounded';
      case 0xe087:
        return 'favorite_border_rounded';
      case 0xf052:
        return 'school_rounded';
      case 0xf053:
        return 'sports_basketball_rounded';
      case 0xf04d:
        return 'shopping_cart_rounded';
      case 0xf04e:
        return 'apartment_rounded';
      default:
        return 'flight_takeoff_rounded';
    }
  }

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
            child: Column(
              children: [
                _buildAppBar(),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: FinwiseTheme.formBg(context),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(60),
                        topRight: Radius.circular(60),
                      ),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 40),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Edit Savings Goal",
                            style: GoogleFonts.poppins(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: FinwiseTheme.textPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 30),
                          _buildTextField("Goal Name", _nameController),
                          const SizedBox(height: 20),
                          _buildTextField("Goal Amount (Rs)", _goalController, keyboardType: TextInputType.number),
                          const SizedBox(height: 20),
                          _buildTextField("Description (optional)", _descriptionController, maxLines: 3),
                          const SizedBox(height: 30),
                          Text(
                            "Select Icon",
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: FinwiseTheme.textPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 15),
                          _buildIconGrid(),
                          const SizedBox(height: 40),
                          _buildSaveButton(),
                          const SizedBox(height: 30),
                        ],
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
        children: [
          IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          const SizedBox(width: 10),
          Text(
            "Edit Savings Goal",
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller,
      {TextInputType keyboardType = TextInputType.text, int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: FinwiseTheme.textPrimary(context),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
          decoration: BoxDecoration(
            color: FinwiseTheme.cardOnForm(context),
            borderRadius: BorderRadius.circular(20),
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            maxLines: maxLines,
            style: GoogleFonts.poppins(
              color: FinwiseTheme.textPrimary(context),
              fontSize: 15,
            ),
            decoration: InputDecoration(
              hintText: "Enter $label",
              hintStyle: GoogleFonts.poppins(
                color: FinwiseTheme.textSecondary(context),
                fontSize: 14,
              ),
              border: InputBorder.none,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildIconGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 15,
        mainAxisSpacing: 15,
      ),
      itemCount: _icons.length,
      itemBuilder: (context, index) {
        final icon = _icons[index];
        final isSelected = icon.codePoint == _selectedIcon.codePoint;
        return GestureDetector(
          onTap: () => setState(() => _selectedIcon = icon),
          child: Container(
            decoration: BoxDecoration(
              color: isSelected ? kCategoryColor : FinwiseTheme.cardOnForm(context),
              borderRadius: BorderRadius.circular(15),
              border: isSelected ? Border.all(color: kCategoryColor, width: 2) : null,
            ),
            child: Icon(icon, color: isSelected ? Colors.white : FinwiseTheme.textPrimary(context), size: 32),
          ),
        );
      },
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _saveCategory,
        style: ElevatedButton.styleFrom(
          backgroundColor: kCategoryColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          padding: const EdgeInsets.symmetric(vertical: 16),
        ),
        child: Text(
          "Update Goal",
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
