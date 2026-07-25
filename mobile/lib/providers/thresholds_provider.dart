import 'package:flutter/foundation.dart';
import '../services/api_service.dart';

/// Holds the list of alert-threshold rules. Caches the result so navigating
/// away and back to the Thresholds screen does not trigger another API call
/// unless [loadData] is invoked with [forceRefresh] (e.g. pull-to-refresh or
/// after a create/update/delete mutation).
class ThresholdsProvider extends ChangeNotifier {
  ThresholdsProvider(this._api);

  final ApiService _api;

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
      _hasLoadedOnce = true;
      _error = null;
    } catch (e) {
      _error = e.toString();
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
