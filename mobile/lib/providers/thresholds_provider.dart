import 'package:flutter/foundation.dart';
import '../services/api_service.dart';
import '../services/cache_store.dart';
import '../services/connectivity_service.dart';

/// Holds the list of alert-threshold rules. Caches the result so navigating
/// away and back to the Thresholds screen does not trigger another API call
/// unless [loadData] is invoked with [forceRefresh] (e.g. pull-to-refresh or
/// after a create/update/delete mutation). Falls back to the last synced
/// copy on disk when the server is unreachable.
class ThresholdsProvider extends ChangeNotifier {
  ThresholdsProvider(this._api);

  final ApiService _api;

  static const String _cacheKey = 'thresholds';

  List<Map<String, dynamic>> _thresholds = [];
  List<Map<String, dynamic>> get thresholds => List.unmodifiable(_thresholds);

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _hasLoadedOnce = false;
  bool get hasLoadedOnce => _hasLoadedOnce;

  String? _error;
  String? get error => _error;

  Future<void> loadData({bool forceRefresh = false}) async {
    if (_isLoading) return;
    if (_hasLoadedOnce && !forceRefresh) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final list = await _api.getThresholds();
      _thresholds = list;
      ConnectivityService.instance.noteDataSync(DateTime.now());
      await CacheStore.put(_cacheKey, list);
      _hasLoadedOnce = true;
      _error = null;
    } catch (e) {
      final cached = await CacheStore.get(_cacheKey);
      if (cached != null && cached.data is List) {
        _thresholds = (cached.data as List)
            .whereType<Map<String, dynamic>>()
            .toList();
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

  /// Delete a rule and refresh from the API. Callers may pass [forceRefresh]
  /// to bypass the cache for the subsequent reload.
  Future<void> deleteThreshold(int id, {bool forceRefresh = true}) async {
    await _api.deleteThreshold(id);
    await loadData(forceRefresh: forceRefresh);
  }
}
