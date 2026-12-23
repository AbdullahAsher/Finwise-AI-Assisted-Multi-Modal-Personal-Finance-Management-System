import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';

class SignUpViewModel extends ChangeNotifier {
  final AuthService authService;

  SignUpViewModel(this.authService);

  bool _isObscured = true;
  bool _isConfirmObscured = true;
  String? _errorText;
  bool _isLoading = false;

  bool get isObscured => _isObscured;
  bool get isConfirmObscured => _isConfirmObscured;
  String? get errorText => _errorText;
  bool get isLoading => _isLoading;

  bool hasUppercase = false;
  bool hasDigits = false;
  bool hasSpecialCharacters = false;
  bool hasMinLength = false;

  void toggleObscured() {
    _isObscured = !_isObscured;
    notifyListeners();
  }

  void toggleConfirmObscured() {
    _isConfirmObscured = !_isConfirmObscured;
    notifyListeners();
  }

  void validatePassword(String password) {
    hasUppercase = password.contains(RegExp(r'[A-Z]'));
    hasDigits = password.contains(RegExp(r'[0-9]'));
    hasSpecialCharacters = password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'));
    hasMinLength = password.length >= 8;
    notifyListeners();
  }

  String? validate({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
  }) {
    if (fullName.isEmpty || email.isEmpty) {
      return 'Please complete all required fields.';
    }
    if (!email.contains('@')) {
      return 'Please enter a valid email address.';
    }
    if (!AuthService.isAllowedEmailDomain(email)) {
      return AuthService.allowedDomainMessage();
    }
    if (!hasUppercase || !hasDigits || !hasSpecialCharacters || !hasMinLength) {
      return 'Please meet all password requirements.';
    }
    if (password != confirmPassword) {
      return 'Passwords do not match.';
    }
    return null;
  }

  Future<bool> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    _errorText = null;
    _isLoading = true;
    notifyListeners();

    try {
      final saved = await authService.signUp(
        fullName: fullName,
        email: email,
        password: password,
      );
      _isLoading = false;
      notifyListeners();
      return saved;
    } on FirebaseAuthException catch (e) {
      _errorText = _getAuthErrorMessage(e.code);
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  String _getAuthErrorMessage(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'unauthorized-domain':
        return AuthService.allowedDomainMessage();
      case 'weak-password':
        return 'Password is too weak. Please use a stronger password.';
      case 'operation-not-allowed':
        return 'Email/password accounts are not enabled.';
      default:
        return 'Sign up failed. Please try again.';
    }
  }
}
