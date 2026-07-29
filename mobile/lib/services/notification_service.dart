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

  static Future<void> init() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    const settings = InitializationSettings(android: android, iOS: ios);
    await _plugin.initialize(settings);
  }

  static Future<void> showAlert({
    required int id,
    required String title,
    required String body,
    String type = 'alert',
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'sentryops_alerts',
      'SentryOps Alerts',
      channelDescription: 'Critical backup and server alerts',
      importance: Importance.high,
      priority: Priority.high,
    );
    const iosDetails = DarwinNotificationDetails();
    const details = NotificationDetails(android: androidDetails, iOS: iosDetails);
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
