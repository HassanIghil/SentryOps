import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

/// Tracks a pending "open notifications page" request from a push tap.
/// Always notifies listeners on [request], even if the flag was already set,
/// so no tap is ever lost.
class PendingOpen extends ChangeNotifier {
  bool _flag = false;

  bool get isSet => _flag;

  void request() {
    _flag = true;
    notifyListeners();
  }

  bool consume() {
    if (!_flag) return false;
    _flag = false;
    return true;
  }
}

class PushService {
  static FirebaseMessaging? _messaging;
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  /// Set when the user taps a push notification but the app cannot navigate
  /// safely yet (cold start, or currently on the login/splash screens). The
  /// Shell listens to this and opens the Notifications page from its own
  /// context, guaranteeing a sane navigation stack.
  static final PendingOpen pendingOpen = PendingOpen();

  static bool _alreadyOpened = false;

  /// Open the Notifications page on top of the Shell. Safe to call multiple
  /// times: duplicates are ignored while the page is already open, and
  /// nothing happens unless a notification tap is pending.
  static Future<void> openNotifications(BuildContext shellContext) async {
    if (_alreadyOpened) return;
    if (!pendingOpen.consume()) return;
    _alreadyOpened = true;
    await Navigator.pushNamed(shellContext, '/notifications');
    _alreadyOpened = false;
  }

  static bool get hasPendingOpen => pendingOpen.isSet;

  static bool get isSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static Future<bool> alertsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('push_alerts_enabled') ?? true;
  }

  static Future<void> setAlertsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('push_alerts_enabled', enabled);
  }

  /// Initialize Firebase + FCM and wire message handlers.
  /// Call once at app startup, before runApp.
  /// No-op on web/desktop (FCM is a native-mobile channel).
  static Future<void> init() async {
    if (!isSupported) return;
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
    if (!isSupported) return;
    if (!await alertsEnabled()) return;
    final token = await _currentToken();
    if (token == null) return;
    await api.registerDevice(token, Platform.isIOS ? 'ios' : 'android');
  }

  /// Remove this device from the backend (call on logout).
  static Future<void> unregisterToken(ApiService api) async {
    if (!isSupported) return;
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
    pendingOpen.request();
  }

  static Future<void> _handleInitialMessage() async {
    final message = await _messaging?.getInitialMessage();
    if (message != null) {
      await _recordTapped(message);
      pendingOpen.request();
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
