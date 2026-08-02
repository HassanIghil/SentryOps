import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight disk cache for API responses (last-known data).
///
/// Values are JSON-encodable (Map or List) plus the moment they were saved,
/// so screens can show "showing data from X" when the server is unreachable.
class CachedEntry {
  final dynamic data;
  final DateTime savedAt;

  CachedEntry({required this.data, required this.savedAt});
}

class CacheStore {
  static const String _prefix = 'cache:';

  static Future<void> put(String key, dynamic value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefix + key,
      jsonEncode({'saved_at': DateTime.now().toIso8601String(), 'data': value}),
    );
  }

  static Future<CachedEntry?> get(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefix + key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return CachedEntry(
        data: decoded['data'],
        savedAt:
            DateTime.tryParse((decoded['saved_at'] as String?) ?? '') ??
            DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> remove(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefix + key);
  }

  /// Drop every cached response (called on sign out).
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where((k) => k.startsWith(_prefix)).toList();
    for (final key in keys) {
      await prefs.remove(key);
    }
  }
}
