import 'package:flutter/foundation.dart';
import '../services/api_service.dart';

/// Holds the AI insights summary payload returned by the `/insights/summary`
/// endpoint. Caches the result so the Insights tab does not re-fetch on
/// every navigation. A pull-to-refresh triggers [loadData] with
/// [forceRefresh] set to true.
class InsightsProvider extends ChangeNotifier {
  InsightsProvider(this._api);

  final ApiService _api;

  Map<String, dynamic> _data = {};
  Map<String, dynamic> get data => _data;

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
      final data = await _api.getAiSummary();
      _data = data;
      _hasLoadedOnce = true;
      _error = null;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> applyRecommendation(
    String id,
    Map<String, dynamic> recommendation,
  ) async {
    final ok = await _api.applyRecommendation(id);
    if (ok) {
      _markActionStatus(id, 'applied');
      notifyListeners();
    }
  }

  Future<void> ignoreRecommendation(String id) async {
    final ok = await _api.ignoreRecommendation(id);
    if (ok) {
      _markActionStatus(id, 'ignored');
      notifyListeners();
    }
  }

  Future<void> rateRecommendation(
    String id, {
    int? rating,
    bool? wasHelpful,
    String? comment,
  }) async {
    await _api.rateRecommendation(
      id,
      rating: rating,
      wasHelpful: wasHelpful,
      comment: comment,
    );
  }

  void _markActionStatus(String id, String status) {
    final priorityServers = _data['priority_servers'];
    if (priorityServers is List) {
      for (var i = 0; i < priorityServers.length; i++) {
        final server = priorityServers[i];
        if (server is Map) {
          final actions = server['recommended_actions'];
          if (actions is List) {
            for (var j = 0; j < actions.length; j++) {
              final action = actions[j];
              if (action is Map && action['id']?.toString() == id) {
                actions[j] = {...action, 'status': status};
              }
            }
          }
        }
      }
    }
  }
}
