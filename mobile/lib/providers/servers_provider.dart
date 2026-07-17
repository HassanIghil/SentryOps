import 'package:flutter/foundation.dart';
import '../models/server.dart';
import '../services/api_service.dart';

/// Holds the list of supervised servers and exposes a cached `loadData`
/// that skips the API call when data has already been fetched (unless a
/// [forceRefresh] is requested). Shared by the Dashboard, the threshold
/// form's server picker, and the server-detail screen.
class ServersProvider extends ChangeNotifier {
  ServersProvider(this._api);

  final ApiService _api;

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
      _servers = list.map(Server.fromJson).toList();
      _hasLoadedOnce = true;
      _error = null;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
