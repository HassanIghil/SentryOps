import 'package:flutter/foundation.dart';
import '../models/sync_log.dart';
import '../services/api_service.dart';
import '../services/cache_store.dart';
import '../services/connectivity_service.dart';

/// Holds sync logs per server, keyed by server id, so the Server Detail
/// screen does not refetch when the user navigates back to the same server.
/// Each [loadData] call is scoped to one [serverId] and is cached
/// independently (in memory and on disk); [forceRefresh] bypasses the
/// per-server cache.
class ServerLogsProvider extends ChangeNotifier {
  ServerLogsProvider(this._api);

  final ApiService _api;

  final Map<int, List<SyncLog>> _logs = {};
  final Map<int, bool> _loading = {};
  final Map<int, bool> _loaded = {};
  final Map<int, String?> _errors = {};

  String _cacheKeyFor(int serverId) => 'server_logs:$serverId';

  /// Newest backup first: started_at desc, tie-break id desc. Applied to
  /// both fresh API payloads and disk-cache fallbacks so the Server Detail
  /// list (and anything reading [logsFor]) is always chronological
  /// regardless of backend/cache ordering.
  static List<SyncLog> _sortedNewestFirst(List<SyncLog> logs) {
    final copy = List<SyncLog>.of(logs);
    copy.sort((a, b) {
      final byTime = b.startedAt.compareTo(a.startedAt);
      return byTime != 0 ? byTime : b.id.compareTo(a.id);
    });
    return copy;
  }

  List<SyncLog> logsFor(int serverId) =>
      List.unmodifiable(_logs[serverId] ?? const []);
  bool isLoadingFor(int serverId) => _loading[serverId] ?? false;
  bool hasLoadedOnceFor(int serverId) => _loaded[serverId] ?? false;
  String? errorFor(int serverId) => _errors[serverId];

  Future<void> loadData(int serverId, {bool forceRefresh = false}) async {
    if (_loading[serverId] == true) return;
    if (_loaded[serverId] == true && !forceRefresh) return;

    _loading[serverId] = true;
    _errors[serverId] = null;
    notifyListeners();

    try {
      final json = await _api.getServerSyncLogs(serverId);
      _logs[serverId] = _sortedNewestFirst(
        json.map((j) => SyncLog.fromJson(j)).toList(),
      );
      ConnectivityService.instance.noteDataSync(DateTime.now());
      await CacheStore.put(_cacheKeyFor(serverId), json);
      _loaded[serverId] = true;
      _errors[serverId] = null;
    } catch (e) {
      final cached = await CacheStore.get(_cacheKeyFor(serverId));
      if (cached != null && cached.data is List) {
        _logs[serverId] = _sortedNewestFirst(
          (cached.data as List)
              .whereType<Map<String, dynamic>>()
              .map((j) => SyncLog.fromJson(j))
              .toList(),
        );
        _loaded[serverId] = true;
        _errors[serverId] = null;
        ConnectivityService.instance.noteDataSync(cached.savedAt);
      } else {
        _errors[serverId] = e.toString();
      }
    } finally {
      _loading[serverId] = false;
      notifyListeners();
    }
  }
}
