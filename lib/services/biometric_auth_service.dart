import 'package:local_auth/local_auth.dart';
import 'package:flutter/foundation.dart';

class BiometricAuthService {
  BiometricAuthService._();
  static final BiometricAuthService instance = BiometricAuthService._();

  final LocalAuthentication _localAuth = LocalAuthentication();

  Future<bool> canAuthenticate() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final supported = await _localAuth.isDeviceSupported();
      return canCheck && supported;
    } catch (_) {
      return false;
    }
  }

  /// Prompts the OS fingerprint / biometric sheet.
  Future<bool> authenticate({
    required String localizedReason,
  }) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: localizedReason,
        biometricOnly: true,
        // Follow local_auth defaults for better OS compatibility.
        sensitiveTransaction: true,
        // Prevent false failures if the system auth sheet backgrounds the app.
        persistAcrossBackgrounding: true,
      );
    } on Exception catch (e) {
      // Re-throw so caller can show the real reason to the user.
      // If we just return `false`, the UI can't tell cancel vs misconfiguration.
      debugPrint('BiometricAuthService.authenticate error: $e');
      rethrow;
    }
  }
}

