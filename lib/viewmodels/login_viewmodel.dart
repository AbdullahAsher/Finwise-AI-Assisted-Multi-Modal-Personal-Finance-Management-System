import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';

class LoginViewModel extends ChangeNotifier {
  final AuthService authService;

  LoginViewModel(this.authService);

  bool _isObscured = true;
  String? _errorText;
  bool _isLoading = false;

  bool get isObscured => _isObscured;
  String? get errorText => _errorText;
  bool get isLoading => _isLoading;

  void toggleObscured() {
    _isObscured = !_isObscured;
    notifyListeners();
  }

  void clearError() {
    _errorText = null;
    notifyListeners();
  }

  Future<bool> login({required String email, required String password}) async {
    _errorText = null;
    _isLoading = true;
    notifyListeners();

    try {
      final isValid = await authService.login(email: email, password: password);
      _isLoading = false;
      notifyListeners();
      return isValid;
    } on FirebaseAuthException catch (e) {
      _errorText = _getAuthErrorMessage(e.code);
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  String _getAuthErrorMessage(String code) {
    switch (code) {
      case 'user-not-found':
      case 'invalid-credential':
      case 'wrong-password':
        return 'Invalid email or password. Please try again.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      default:
        return 'Login failed. Please try again.';
    }
  }
}
