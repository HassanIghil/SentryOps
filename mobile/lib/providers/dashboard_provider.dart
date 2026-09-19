import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import '../services/api_service.dart';
import '../services/cache_store.dart';
import '../services/connectivity_service.dart';
import '../utils/format.dart';

/// Holds the aggregate dashboard stats (sync-run totals + volume history)
/// separately from the server list. The servers themselves live in
/// [ServersProvider]; [DashboardProvider] only fetches the `/stats` endpoint
/// and computes the volume history points used by the chart.
class DashboardProvider extends ChangeNotifier {
  DashboardProvider(this._api);

  final ApiService _api;

  static const String _cacheKey = 'dashboard_stats';

  Map<String, dynamic> _stats = {};
  Map<String, dynamic> get stats => _stats;

  List<FlSpot> _volumePoints = [];
  List<FlSpot> get volumePoints => List.unmodifiable(_volumePoints);

  List<String> _volumeDayLabels = [];
  List<String> get volumeDayLabels => List.unmodifiable(_volumeDayLabels);

  List<String> _volumeTooltipLabels = [];
  List<String> get volumeTooltipLabels => List.unmodifiable(_volumeTooltipLabels);

  List<int> _volumeFailedCounts = [];
  List<int> get volumeFailedCounts => List.unmodifiable(_volumeFailedCounts);

  double _volumeAverage = 0;
  double get volumeAverage => _volumeAverage;

  double _volumePeak = 0;
  double get volumePeak => _volumePeak;

  double _volumeTrendDelta = 0;
  double get volumeTrendDelta => _volumeTrendDelta;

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
      _applyStats(stats);
      ConnectivityService.instance.noteDataSync(DateTime.now());
      await CacheStore.put(_cacheKey, stats);
      _hasLoadedOnce = true;
      _error = null;
    } catch (e) {
      final cached = await CacheStore.get(_cacheKey);
      if (cached != null && cached.data is Map) {
        _applyStats(cached.data as Map<String, dynamic>);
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

  void _applyStats(Map<String, dynamic> stats) {
    final daily = (stats['daily'] as List?) ?? [];
    final recentRuns = (stats['recent_runs'] as List?) ?? [];
    final rawVolumes = <double>[];
    final labels = <String>[];
    final tooltipLabels = <String>[];
    final failedCounts = <int>[];
    if (daily.length >= 2) {
      final orderedDaily = daily.reversed.toList();
      for (var i = 0; i < orderedDaily.length; i++) {
        rawVolumes.add(_asDouble(orderedDaily[i]['total_volume']));
        labels.add(_dayLabel(orderedDaily[i]['date'] as String?));
        tooltipLabels.add(_fullDateLabel(orderedDaily[i]['date'] as String?,
            fallback: labels.last));
        failedCounts.add(_asInt(orderedDaily[i]['failed_count']));
      }
    } else {
      final runs = recentRuns.take(30).toList();
      for (var i = 0; i < runs.length; i++) {
        rawVolumes.add(_asDouble(runs[i]['volume_copied_bytes']));
        labels.add(_runLabel(runs[i]['started_at'] as String?, i));
        tooltipLabels.add(_fullDateLabel(runs[i]['started_at'] as String?,
            fallback: labels.last, includeTime: true));
        failedCounts.add(runs[i]['status'] == 'failed' ? 1 : 0);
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

    final sum = rawVolumes.fold<double>(0, (a, b) => a + b);
    final avg = rawVolumes.isEmpty ? 0.0 : sum / rawVolumes.length;
    final peak =
        rawVolumes.isEmpty ? 0.0 : rawVolumes.fold<double>(0, (a, b) => a > b ? a : b);
    final first = rawVolumes.isEmpty ? 0.0 : rawVolumes.first;
    final last = rawVolumes.isEmpty ? 0.0 : rawVolumes.last;
    final trend = first == 0
        ? (last > 0 ? 100.0 : 0.0)
        : (last - first) / first * 100;

    _stats = stats;
    _volumePoints = points;
    _volumeDayLabels = labels;
    _volumeTooltipLabels = tooltipLabels;
    _volumeFailedCounts = failedCounts;
    _volumeAverage = avg / divisor;
    _volumePeak = peak / divisor;
    _volumeTrendDelta = trend;
    _volumeCaption = '$rangeLabel, $unit';
  }

  String _dayLabel(String? isoDate) {
    if (isoDate == null) return '';
    final d = DateTime.tryParse(isoDate);
    if (d == null) return '';
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return '${weekdays[d.weekday - 1]} ${d.day}';
  }

  String _fullDateLabel(String? iso,
      {required String fallback, bool includeTime = false}) {
    final date = DateTime.tryParse(iso ?? '');
    if (date == null) return fallback;
    final day = '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    return includeTime
        ? '$day ${date.hour.toString().padLeft(2, '0')}:'
            '${date.minute.toString().padLeft(2, '0')}'
        : day;
  }

  String _runLabel(String? iso, int index) {
    final d = DateTime.tryParse(iso ?? '');
    if (d == null) return '#${index + 1}';
    return '${d.hour}:${d.minute.toString().padLeft(2, '0')}';
  }

  int _asInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  double _asDouble(dynamic value, {double fallback = 0}) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? fallback;
  }
}
