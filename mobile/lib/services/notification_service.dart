import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationEvent {
  final int id;
  final String title;
  final String body;
  final DateTime timestamp;
  final String type;

  NotificationEvent({
    required this.id,
    required this.title,
    required this.body,
    DateTime? timestamp,
    this.type = 'alert',
  }) : timestamp = timestamp ?? DateTime.now();
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static final List<NotificationEvent> _history = [];
  static List<NotificationEvent> get history => List.unmodifiable(_history);

  static int _nextId = 0;

  static const String channelId = 'sentryops_alerts';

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
  }

  static Future<void> showAlert({
    required int id,
    required String title,
    required String body,
    String type = 'alert',
  }) async {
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

    _history.insert(0, NotificationEvent(
      id: _nextId++,
      title: title,
      body: body,
      type: type,
    ));
  }

  static void clearHistory() {
    _history.clear();
  }
}
