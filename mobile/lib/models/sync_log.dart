class SyncLog {
  final int id;
  final int serverId;
  final String status;
  final int volumeCopiedBytes;
  final int durationSeconds;
  final int bandwidthBps;
  final int filesTransferred;
  final String? errorMessage;
  final DateTime startedAt;
  final DateTime? endedAt;

  SyncLog({
    required this.id,
    required this.serverId,
    required this.status,
    required this.volumeCopiedBytes,
    required this.durationSeconds,
    required this.bandwidthBps,
    required this.filesTransferred,
    this.errorMessage,
    required this.startedAt,
    this.endedAt,
  });

  static int _intValue(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static DateTime? _dateValue(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  factory SyncLog.fromJson(Map<String, dynamic> json) {
    return SyncLog(
      id: _intValue(json['id']),
      serverId: _intValue(json['server_id']),
      status: json['status']?.toString() ?? 'success',
      volumeCopiedBytes: _intValue(json['volume_copied_bytes']),
      durationSeconds: _intValue(json['duration_seconds']),
      bandwidthBps: _intValue(json['bandwidth_bps']),
      filesTransferred: _intValue(json['files_transferred']),
      errorMessage: json['error_message']?.toString(),
      startedAt: _dateValue(json['started_at']) ?? DateTime.now(),
      endedAt: _dateValue(json['ended_at']),
    );
  }
}
