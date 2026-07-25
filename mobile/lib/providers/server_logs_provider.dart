import 'package:flutter/foundation.dart';
import '../models/sync_log.dart';
import '../services/api_service.dart';

/// Holds sync logs per server, keyed by server id, so the Server Detail
/// screen does not refetch when the user navigates back to the same server.
/// Each [loadData] call is scoped to one [serverId] and is cached
/// independently; [forceRefresh] bypasses the per-server cache.
class ServerLogsProvider extends ChangeNotifier {
  ServerLogsProvider(this._api);

  final ApiService _api;

  final Map<int, List<SyncLog>> _logs = {};
  final Map<int, bool> _loading = {};
  final Map<int, bool> _loaded = {};
  final Map<int, String?> _errors = {};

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
      _logs[serverId] = json.map((j) => SyncLog.fromJson(j)).toList();
      _loaded[serverId] = true;
      _errors[serverId] = null;
    } catch (e) {
      _errors[serverId] = e.toString();
    } finally {
      _loading[serverId] = false;
      notifyListeners();
    }
  }
}
