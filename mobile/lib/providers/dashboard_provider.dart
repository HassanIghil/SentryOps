import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import '../models/alert_threshold.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';
import 'thresholds_provider.dart';

/// Holds the aggregate dashboard stats (sync-run totals + volume history)
/// separately from the server list. The servers themselves live in
/// [ServersProvider]; [DashboardProvider] only fetches the `/stats` endpoint
/// and computes the volume history points used by the chart.
class DashboardProvider extends ChangeNotifier {
  DashboardProvider(this._api, this._thresholdsProvider);

  final ApiService _api;
  final ThresholdsProvider _thresholdsProvider;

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

  final Set<String> _notifiedEventIds = {};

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

      _checkFailedSyncs(stats);
      await _checkThresholdBreaches(stats);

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

  void _checkFailedSyncs(Map<String, dynamic> stats) {
    final recentRuns = (stats['recent_runs'] as List?) ?? [];
    for (final run in recentRuns) {
      if (run is Map && run['status'] == 'failed') {
        final hostname = run['hostname']?.toString() ?? 'Unknown';
        final runId = run['id']?.toString() ?? '';
        final serverId = run['server_id']?.toString() ?? '0';
        final eventId = 'sync_fail_${serverId}_$runId';
        if (_notifiedEventIds.contains(eventId)) continue;
        _notifiedEventIds.add(eventId);
        NotificationService.showAlert(
          id: eventId.hashCode,
          title: 'Backup Failed on $hostname',
          body: 'Sync run #$runId failed for $hostname',
          type: 'sync_fail',
        );
      }
    }
  }

  Future<void> _checkThresholdBreaches(Map<String, dynamic> stats) async {
    await _thresholdsProvider.loadData();
    final thresholds = _thresholdsProvider.thresholds;
    final totals = stats['totals'] is Map<String, dynamic>
        ? stats['totals'] as Map<String, dynamic>
        : <String, dynamic>{};
    for (final t in thresholds) {
      final threshold = AlertThreshold.fromJson(t);
      if (!threshold.isActive) continue;
      final metricValue = _metricFromTotals(totals, threshold.metric);
      if (metricValue == null) continue;
      final breached = _isBreached(metricValue, threshold.operator, threshold.value);
      if (!breached) continue;
      final eventId = 'threshold_${threshold.id ?? threshold.metric}_${threshold.serverId}';
      if (_notifiedEventIds.contains(eventId)) continue;
      _notifiedEventIds.add(eventId);
      NotificationService.showAlert(
        id: eventId.hashCode,
        title: 'Alert: ${threshold.metric} threshold breached',
        body: '${threshold.metric} ${_operatorLabel(threshold.operator)} ${threshold.value} (current: ${metricValue.toStringAsFixed(1)})',
        type: 'threshold_breach',
      );
    }
  }

  double? _metricFromTotals(Map<String, dynamic> totals, String metric) {
    switch (metric) {
      case 'failed_runs':
        return _asDouble(totals['failed_runs']);
      case 'total_runs':
        return _asDouble(totals['total_runs']);
      case 'volume_bytes':
        return _asDouble(totals['volume_bytes']);
      case 'success_rate':
        final total = _asDouble(totals['total_runs']);
        if (total == 0) return null;
        final failed = _asDouble(totals['failed_runs']);
        return ((total - failed) / total) * 100;
      default:
        return null;
    }
  }

  String _operatorLabel(String op) {
    switch (op) {
      case 'gt': return '>';
      case 'lt': return '<';
      case 'gte': return '>=';
      case 'lte': return '<=';
      case 'eq': return '=';
      default: return op;
    }
  }

  bool _isBreached(double actual, String operator, double threshold) {
    switch (operator) {
      case 'gt': return actual > threshold;
      case 'lt': return actual < threshold;
      case 'gte': return actual >= threshold;
      case 'lte': return actual <= threshold;
      case 'eq': return actual == threshold;
      default: return false;
    }
  }

  double _asDouble(dynamic value, {double fallback = 0}) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? fallback;
  }
}
