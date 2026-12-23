import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// How the app restores the Firebase session after biometric success.
enum FingerprintLoginBackend {
  emailPassword,
  google,
}

/// Data read from secure storage to perform fingerprint login.
class FingerprintStoredLogin {
  const FingerprintStoredLogin({
    required this.backend,
    required this.email,
    this.password,
  });

  final FingerprintLoginBackend backend;
  final String email;
  final String? password;
}

class FingerprintLoginService {
  FingerprintLoginService._();
  static final FingerprintLoginService instance = FingerprintLoginService._();

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  static const String _emailKey = 'fingerprint_login_email';
  static const String _passwordKey = 'fingerprint_login_password';
  static const String _backendKey = 'fingerprint_login_backend';

  static const String _backendPassword = 'password';
  static const String _backendGoogle = 'google';

  Future<void> enable({required String email, required String password}) async {
    await _storage.write(key: _backendKey, value: _backendPassword);
    await _storage.write(key: _emailKey, value: email);
    await _storage.write(key: _passwordKey, value: password);
  }

  /// Google-only Firebase accounts: no password; sign-in uses Google after biometric.
  Future<void> enableGoogle({required String email}) async {
    await _storage.write(key: _backendKey, value: _backendGoogle);
    await _storage.write(key: _emailKey, value: email);
    await _storage.delete(key: _passwordKey);
  }

  Future<void> disable() async {
    await _storage.delete(key: _emailKey);
    await _storage.delete(key: _passwordKey);
    await _storage.delete(key: _backendKey);
  }

  Future<bool> isEnabled() async {
    final email = await _storage.read(key: _emailKey);
    if (email == null || email.trim().isEmpty) return false;
    final backend = await _storage.read(key: _backendKey);
    if (backend == _backendGoogle) return true;
    final password = await _storage.read(key: _passwordKey);
    return password != null && password.isNotEmpty;
  }

  /// Returns null if fingerprint login is not configured.
  Future<FingerprintStoredLogin?> getStoredLogin() async {
    final emailRaw = await _storage.read(key: _emailKey);
    final email = emailRaw?.trim();
    if (email == null || email.isEmpty) return null;

    final backend = await _storage.read(key: _backendKey);
    if (backend == _backendGoogle) {
      return FingerprintStoredLogin(
        backend: FingerprintLoginBackend.google,
        email: email,
      );
    }

    final password = await _storage.read(key: _passwordKey);
    if (password != null && password.isNotEmpty) {
      return FingerprintStoredLogin(
        backend: FingerprintLoginBackend.emailPassword,
        email: email,
        password: password,
      );
    }
    return null;
  }

  Future<Map<String, String>?> getCredentials() async {
    final login = await getStoredLogin();
    if (login == null || login.backend != FingerprintLoginBackend.emailPassword) return null;
    final p = login.password;
    if (p == null || p.isEmpty) return null;
    return {'email': login.email, 'password': p};
  }
}

