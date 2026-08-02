import 'package:flutter/foundation.dart';
import '../models/server.dart';
import '../services/api_service.dart';
import '../services/cache_store.dart';
import '../services/connectivity_service.dart';

/// Holds the list of supervised servers and exposes a cached `loadData`
/// that skips the API call when data has already been fetched (unless a
/// [forceRefresh] is requested). Shared by the Dashboard, the threshold
/// form's server picker, and the server-detail screen.
class ServersProvider extends ChangeNotifier {
  ServersProvider(this._api);

  final ApiService _api;

  static const String _cacheKey = 'servers';

  List<Server> _servers = [];
  List<Server> get servers => List.unmodifiable(_servers);

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _hasLoadedOnce = false;
  bool get hasLoadedOnce => _hasLoadedOnce;

  String? _error;
  String? get error => _error;

  Server? findById(int id) {
    for (final s in _servers) {
      if (s.id == id) return s;
    }
    return null;
  }

  Future<void> loadData({bool forceRefresh = false}) async {
    if (_isLoading) return;
    if (_hasLoadedOnce && !forceRefresh) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final list = await _api.getServers();
      _apply(list);
      ConnectivityService.instance.noteDataSync(DateTime.now());
      await CacheStore.put(_cacheKey, list);
      _hasLoadedOnce = true;
      _error = null;
    } catch (e) {
      final cached = await CacheStore.get(_cacheKey);
      if (cached != null && cached.data is List) {
        _apply((cached.data as List).cast<Map<String, dynamic>>());
        _hasLoadedOnce = true;
        _error = null;
        ConnectivityService.instance.noteDataSync(cached.savedAt);
      } else {
        _error = e.toString();
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _apply(List<Map<String, dynamic>> raw) {
    _servers = raw.map(Server.fromJson).toList();
  }
}
