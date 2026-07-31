import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import '../services/api_service.dart';
import '../utils/format.dart';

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
      final rawVolumes = <double>[];
      if (daily.length >= 2) {
        final orderedDaily = daily.reversed.toList();
        for (var i = 0; i < orderedDaily.length; i++) {
          rawVolumes.add(_asDouble(orderedDaily[i]['total_volume']));
        }
      } else {
        final runs = recentRuns.take(30).toList();
        for (var i = 0; i < runs.length; i++) {
          rawVolumes.add(_asDouble(runs[i]['volume_copied_bytes']));
        }
      }

      final maxVol = rawVolumes.fold<double>(0, (a, b) => a > b ? a : b);
      final (divisor, unit) = pickBytesUnit(maxVol);
      final rangeLabel = daily.length >= 2 ? '7 days' : 'recent runs';
      final points = rawVolumes
          .asMap()
          .entries
          .map((e) => FlSpot(e.key.toDouble(), e.value / divisor))
          .toList();

      _stats = stats;
      _volumePoints = points;
      _volumeCaption = '$rangeLabel, $unit';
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
