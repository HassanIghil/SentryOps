import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'api_service.dart';
import 'notification_service.dart';

/// FCM background handler. Runs in a separate isolate when the app is in
/// the background; persists the event so it appears on the Notifications
/// screen. The OS already shows the tray notification itself (the backend
/// always sends a `notification` block), so we only record history here.
@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  final n = message.notification;
  if (n == null) return;
  await NotificationService.recordEvent(
    id:
        message.data['run_id']?.hashCode ??
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
    title: n.title ?? 'SentryOps Alert',
    body: n.body ?? '',
    type: message.data['type'] ?? 'alert',
    sourceKey: message.data['run_id'],
  );
}

class PushService {
  static FirebaseMessaging? _messaging;
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static bool get _supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Initialize Firebase + FCM and wire message handlers.
  /// Call once at app startup, before runApp.
  /// No-op on web (FCM is a native-mobile channel).
  static Future<void> init() async {
    if (!_supported) return;
    await Firebase.initializeApp();
    _messaging = FirebaseMessaging.instance;

    await _messaging?.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);
    FirebaseMessaging.onMessage.listen(_onForeground);
    FirebaseMessaging.onMessageOpenedApp.listen(_onOpened);
    _handleInitialMessage();
  }

  /// Send the device FCM token to the backend so pushes can target this phone.
  static Future<void> registerToken(ApiService api) async {
    if (!_supported) return;
    final token = await _currentToken();
    if (token == null) return;
    await api.registerDevice(token, Platform.isIOS ? 'ios' : 'android');
  }

  /// Remove this device from the backend (call on logout).
  static Future<void> unregisterToken(ApiService api) async {
    if (!_supported) return;
    final token = await _currentToken();
    if (token == null) return;
    await api.unregisterDevice(token);
  }

  static Future<String?> _currentToken() async {
    if (_messaging == null) return null;
    try {
      return await _messaging!.getToken();
    } catch (_) {
      return null;
    }
  }

  static void _onForeground(RemoteMessage message) {
    final n = message.notification;
    if (n == null) return;
    NotificationService.showAlert(
      id:
          message.data['run_id']?.hashCode ??
          DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title: n.title ?? 'SentryOps Alert',
      body: n.body ?? '',
      type: message.data['type'] ?? 'alert',
      sourceKey: message.data['run_id'],
    );
  }

  static void _onOpened(RemoteMessage message) {
    _recordTapped(message);
    navigatorKey.currentState?.pushNamed('/notifications');
  }

  static Future<void> _handleInitialMessage() async {
    final message = await _messaging?.getInitialMessage();
    if (message != null) {
      await _recordTapped(message);
      navigatorKey.currentState?.pushNamed('/notifications');
    }
  }

  /// Record a notification the user tapped (covers app-killed state where
  /// no Dart handler ran at delivery time).
  static Future<void> _recordTapped(RemoteMessage message) async {
    final n = message.notification;
    if (n == null) return;
    await NotificationService.recordEvent(
      id:
          message.data['run_id']?.hashCode ??
          DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title: n.title ?? 'SentryOps Alert',
      body: n.body ?? '',
      type: message.data['type'] ?? 'alert',
      sourceKey: message.data['run_id'],
    );
  }
}
