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

  factory SyncLog.fromJson(Map<String, dynamic> json) {
    return SyncLog(
      id: json['id'] as int,
      serverId: json['server_id'] as int,
      status: json['status'] as String? ?? 'success',
      volumeCopiedBytes: json['volume_copied_bytes'] as int? ?? 0,
      durationSeconds: json['duration_seconds'] as int? ?? 0,
      bandwidthBps: json['bandwidth_bps'] as int? ?? 0,
      filesTransferred: json['files_transferred'] as int? ?? 0,
      errorMessage: json['error_message'] as String?,
      startedAt: DateTime.tryParse(json['started_at'] as String? ?? '') ?? DateTime.now(),
      endedAt: json['ended_at'] != null
          ? DateTime.tryParse(json['ended_at'] as String)
          : null,
    );
  }
}
