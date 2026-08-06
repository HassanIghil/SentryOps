import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Which biometric the device has enrolled (for icon/label choices).
enum BiometricKind { fingerprint, face, unknown }

/// Device biometric (fingerprint / Face ID) sign-in support.
///
/// Mirrors [PushService]'s static style: a flag in SharedPreferences plus a
/// credential vault in secure storage so the app can re-authenticate a fresh
/// session (e.g. after sign-out) without asking for the password again.
class BiometricService {
  static const String _enabledKey = 'biometric_enabled';
  static const String _promptShownKey = 'biometric_prompt_shown';
  static const String _emailKey = 'biometric_email';
  static const String _passwordKey = 'biometric_password';

  static const FlutterSecureStorage _secure = FlutterSecureStorage();
  static final LocalAuthentication _auth = LocalAuthentication();

  /// True when the platform can perform biometric authentication at all
  /// (mobile only; safe on web/desktop where the plugin is unavailable).
  static Future<bool> isSupported() async {
    if (kIsWeb) return false;
    try {
      return await _auth.isDeviceSupported() && await _auth.canCheckBiometrics;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// The kind of biometric the device has enrolled, or [BiometricKind.unknown]
  /// when none (or unsupported).
  static Future<BiometricKind> enrolledKind() async {
    if (kIsWeb) return BiometricKind.unknown;
    try {
      final bios = await _auth.getAvailableBiometrics();
      if (bios.contains(BiometricType.face)) return BiometricKind.face;
      if (bios.contains(BiometricType.fingerprint)) {
        return BiometricKind.fingerprint;
      }
      // Windows cannot query specific types; it reports a generic "strong"
      // factor (Windows Hello) which we surface as fingerprint.
      if (bios.contains(BiometricType.strong)) {
        return BiometricKind.fingerprint;
      }
      return BiometricKind.unknown;
    } on MissingPluginException {
      return BiometricKind.unknown;
    } catch (_) {
      return BiometricKind.unknown;
    }
  }

  static Future<bool> hasEnrolledBiometrics() async {
    return await enrolledKind() != BiometricKind.unknown;
  }

  /// Whether the user opted into biometric sign-in.
  static Future<bool> get enabled async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_enabledKey) ?? false;
  }

  static Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);
  }

  /// Whether the one-time "enable biometrics?" prompt was already shown.
  static Future<bool> get promptShown async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_promptShownKey) ?? false;
  }

  static Future<void> setPromptShown(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_promptShownKey, value);
  }

  /// Prompts the OS biometric dialog. Returns true only on a successful
  /// fingerprint / Face ID match.
  static Future<bool> authenticate({required String reason}) async {
    try {
      final isMobile =
          defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS;
      return await _auth.authenticate(
        localizedReason: reason,
        options: isMobile
            ? const AuthenticationOptions(
                biometricOnly: true,
                stickyAuth: true,
              )
            : const AuthenticationOptions(),
      );
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> saveCredentials(String email, String password) async {
    await _secure.write(key: _emailKey, value: email);
    await _secure.write(key: _passwordKey, value: password);
  }

  static Future<({String email, String password})?> readCredentials() async {
    try {
      final email = await _secure.read(key: _emailKey);
      final password = await _secure.read(key: _passwordKey);
      if (email == null ||
          email.isEmpty ||
          password == null ||
          password.isEmpty) {
        return null;
      }
      return (email: email, password: password);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearCredentials() async {
    try {
      await _secure.delete(key: _emailKey);
      await _secure.delete(key: _passwordKey);
    } catch (_) {}
  }

  /// Disables the feature and wipes the vault (e.g. password change or a
  /// rejected stored credential).
  static Future<void> disable() async {
    await setEnabled(false);
    await clearCredentials();
  }
}
