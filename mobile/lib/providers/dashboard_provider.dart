import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import '../services/api_service.dart';

/// Holds the aggregate dashboard stats (sync-run totals + volume history)
/// separately from the server list. The servers themselves live in
/// [ServersProvider]; [DashboardProvider] only fetches the `/stats` endpoint
/// and computes the volume history points used by the chart.
class DashboardProvider extends ChangeNotifier {
  DashboardProvider(this._api);

  final ApiService _api;

  Map<String, dynamic> _stats = {};
  Map<String, dynamic> get stats => _stats;

  List<FlSpot> _volumePoints = [];
  List<FlSpot> get volumePoints => List.unmodifiable(_volumePoints);

  String _volumeCaption = '7 days, GB';
  String get volumeCaption => _volumeCaption;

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
      final stats = await _api.getStats(days: 7);
      final daily = (stats['daily'] as List?) ?? [];
      final recentRuns = (stats['recent_runs'] as List?) ?? [];
      final points = <FlSpot>[];
      var caption = '7 days, GB';
      if (daily.length >= 2) {
        final orderedDaily = daily.reversed.toList();
        for (var i = 0; i < orderedDaily.length; i++) {
          final vol = _asDouble(orderedDaily[i]['total_volume']);
          points.add(FlSpot(i.toDouble(), vol / 1e9));
        }
      } else {
        final runs = recentRuns.take(30).toList();
        caption = 'recent runs, GB';
        for (var i = 0; i < runs.length; i++) {
          final vol = _asDouble(runs[i]['volume_copied_bytes']);
          points.add(FlSpot(i.toDouble(), vol / 1e9));
        }
      }

      _stats = stats;
      _volumePoints = points;
      _volumeCaption = caption;
      _hasLoadedOnce = true;
      _error = null;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  double _asDouble(dynamic value, {double fallback = 0}) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? fallback;
  }
}
