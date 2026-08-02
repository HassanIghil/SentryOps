import 'package:flutter/foundation.dart';

/// Tracks real server reachability for the whole app.
///
/// Every successful API response flips the app back online; network-level
/// failures (connection refused, timeouts) flip it offline. The Shell shows
/// a banner while offline. Auth rejections (401) are NOT treated as offline.
class ConnectivityService extends ChangeNotifier {
  ConnectivityService._();

  static final ConnectivityService instance = ConnectivityService._();

  bool _isOffline = false;
  bool get isOffline => _isOffline;

  DateTime? _offlineSince;
  DateTime? get offlineSince => _offlineSince;

  DateTime? _lastOnlineAt;
  DateTime? get lastOnlineAt => _lastOnlineAt;

  /// Call after any successful API response.
  void reportOnline() {
    if (!_isOffline) return;
    _isOffline = false;
    _offlineSince = null;
    _lastOnlineAt = DateTime.now();
    notifyListeners();
  }

  /// Call after a network-level failure (no valid HTTP response).
  void reportOffline() {
    if (_isOffline) return;
    _isOffline = true;
    _offlineSince = DateTime.now();
    notifyListeners();
  }

  void reset() {
    _isOffline = false;
    _offlineSince = null;
    _lastOnlineAt = null;
    notifyListeners();
  }
}
