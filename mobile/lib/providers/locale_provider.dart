import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the app's current locale and persists the user's manual override.
class LocaleProvider extends ChangeNotifier {
  static const _key = 'app_locale';
  static const supportedLocales = [
    Locale('en'),
    Locale('fr'),
  ];

  Locale _locale;
  bool _initialized = false;
  bool _overrideSet = false;

  LocaleProvider({Locale? initialLocale})
      : _locale = initialLocale ?? _systemLocale();

  Locale get locale => _locale;

  bool get initialized => _initialized;

  bool get isUsingSystemLocale => !_overrideSet;

  static Locale _systemLocale() {
    final lang = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return lang == 'fr' ? const Locale('fr') : const Locale('en');
  }

  /// Restores the saved override, falling back to the device locale.
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved != null) {
      _overrideSet = true;
      _locale = Locale(saved);
      notifyListeners();
    }
  }

  Future<void> setLocale(Locale locale) async {
    if (locale == _locale && _overrideSet) return;
    _locale = locale;
    _overrideSet = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, locale.languageCode);
  }

  Future<void> resetToSystemLocale() async {
    _locale = _systemLocale();
    _overrideSet = false;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}