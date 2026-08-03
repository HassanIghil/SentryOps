import 'dart:convert';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationEvent {
  final int id;
  final String title;
  final String body;
  final DateTime timestamp;
  final String type;
  final String? sourceKey;
  final bool isRead;

  NotificationEvent({
    required this.id,
    required this.title,
    required this.body,
    DateTime? timestamp,
    this.type = 'alert',
    this.sourceKey,
    this.isRead = false,
  }) : timestamp = timestamp ?? DateTime.now();

  NotificationEvent copyWith({bool? isRead}) {
    return NotificationEvent(
      id: id,
      title: title,
      body: body,
      timestamp: timestamp,
      type: type,
      sourceKey: sourceKey,
      isRead: isRead ?? this.isRead,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'timestamp': timestamp.toIso8601String(),
        'type': type,
        'sourceKey': sourceKey,
        'isRead': isRead,
      };

  factory NotificationEvent.fromJson(Map<String, dynamic> json) {
    return NotificationEvent(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      timestamp:
          DateTime.tryParse((json['timestamp'] as String?) ?? '') ??
          DateTime.now(),
      type: (json['type'] as String?) ?? 'alert',
      sourceKey: json['sourceKey'] as String?,
      isRead: (json['isRead'] as bool?) ?? false,
    );
  }
}

/// Records push-alert history in memory AND persists it to disk so
/// notifications received while the app is backgrounded (or after it was
/// killed) still appear on the Notifications screen.
class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static final List<NotificationEvent> _history = [];
  static List<NotificationEvent> get history => List.unmodifiable(_history);

  static final List<VoidCallback> _listeners = [];

  static int _nextId = 0;

  static const String channelId = 'sentryops_alerts';
  static const String _historyKey = 'notification_history';

  static void addListener(VoidCallback callback) => _listeners.add(callback);

  static void removeListener(VoidCallback callback) =>
      _listeners.remove(callback);

  static Future<void> init() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    const settings = InitializationSettings(android: android, iOS: ios);
    await _plugin.initialize(settings);

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();

    // Channel must exist before FCM messages arrive; it carries the
    // custom sound, vibration and LED color for all SentryOps alerts.
    await androidPlugin?.createNotificationChannel(
      AndroidNotificationChannel(
        channelId,
        'SentryOps Alerts',
        description: 'Critical backup and server alerts',
        importance: Importance.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound('sentryops_alert'),
        enableVibration: true,
        vibrationPattern: Int64List.fromList([0, 300, 200, 300]),
        ledColor: const Color(0xFFD32F2F),
      ),
    );

    await loadHistory();
  }

  /// Reload persisted history from disk (called at startup and when the
  /// Notifications screen opens, since background isolates persist events
  /// the main isolate has not seen yet).
  static Future<void> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final loaded =
          decoded
              .whereType<Map<String, dynamic>>()
              .map(NotificationEvent.fromJson)
              .toList();
      _history
        ..clear()
        ..addAll(loaded);
    } catch (_) {
      // Corrupt cache is not fatal; start fresh.
    }
  }

  static Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();

    // Merge with what's already on disk before writing: the FCM background
    // isolate has its own in-memory copy (static state is per-isolate), so a
    // naive overwrite would wipe every event recorded by other isolates.
    final raw = prefs.getString(_historyKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final onDisk = jsonDecode(raw) as List<dynamic>;
        final existing = onDisk
            .whereType<Map<String, dynamic>>()
            .map(NotificationEvent.fromJson);
        for (final event in existing) {
          final duplicate = _history.any((e) => e.sourceKey != null &&
              e.sourceKey == event.sourceKey);
          if (!duplicate) {
            _history.add(event);
          }
        }
        _history.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      } catch (_) {
        // Corrupt cache is not fatal; overwrite it with our copy.
      }
    }

    await prefs.setString(
      _historyKey,
      jsonEncode(_history.map((e) => e.toJson()).toList()),
    );
  }

  static void _notify() {
    for (final listener in List.of(_listeners)) {
      listener();
    }
  }

  /// Show a system notification and record it in history.
  static Future<void> showAlert({
    required int id,
    required String title,
    required String body,
    String type = 'alert',
    String? sourceKey,
  }) async {
    if (sourceKey != null && _alreadyRecorded(sourceKey)) return;

    final androidDetails = AndroidNotificationDetails(
      channelId,
      'SentryOps Alerts',
      channelDescription: 'Critical backup and server alerts',
      importance: Importance.high,
      priority: Priority.high,
      color: const Color(0xFFD32F2F),
      playSound: true,
      sound: RawResourceAndroidNotificationSound('sentryops_alert'),
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 300, 200, 300]),
      category: AndroidNotificationCategory.alarm,
      visibility: NotificationVisibility.public,
    );
    const iosDetails = DarwinNotificationDetails();
    final details = NotificationDetails(android: androidDetails, iOS: iosDetails);
    await _plugin.show(id, title, body, details);

    await _record(
      id: id,
      title: title,
      body: body,
      type: type,
      sourceKey: sourceKey,
    );
  }

  /// Record an event in history without showing a system notification
  /// (used for background/terminated deliveries where the OS already
  /// displayed the tray notification).
  static Future<void> recordEvent({
    required int id,
    required String title,
    required String body,
    String type = 'alert',
    String? sourceKey,
  }) async {
    // Sync with disk first: the FCM background isolate starts with an empty
    // in-memory list, so dedup checks only work after reloading persisted
    // events.
    await loadHistory();
    if (sourceKey != null && _alreadyRecorded(sourceKey)) return;
    await _record(
      id: id,
      title: title,
      body: body,
      type: type,
      sourceKey: sourceKey,
    );
  }

  static bool _alreadyRecorded(String sourceKey) =>
      _history.any((e) => e.sourceKey == sourceKey);

  static Future<void> _record({
    required int id,
    required String title,
    required String body,
    required String type,
    String? sourceKey,
  }) async {
    _history.insert(
      0,
      NotificationEvent(
        id: _nextId++,
        title: title,
        body: body,
        type: type,
        sourceKey: sourceKey,
      ),
    );
    _notify();
    await _persist();
  }

  static Future<void> clearHistory() async {
    _history.clear();
    _notify();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyKey);
  }
}
