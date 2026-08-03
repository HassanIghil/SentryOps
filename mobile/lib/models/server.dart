import 'package:flutter/material.dart';

class Server {
  final int id;
  final String name;
  final String hostname;
  final String? ipAddress;
  final String status;
  final int? diskTotalBytes;
  final int? diskUsedBytes;
  final DateTime? lastSyncAt;
  final double? riskScore;
  final String? riskLabel;
  final int syncRunsCount;
  final int successfulRunsCount;
  final int failedRunsCount;
  final double copiedBytes;

  Server({
    required this.id,
    required this.name,
    required this.hostname,
    this.ipAddress,
    required this.status,
    this.diskTotalBytes,
    this.diskUsedBytes,
    this.lastSyncAt,
    this.riskScore,
    this.riskLabel,
    this.syncRunsCount = 0,
    this.successfulRunsCount = 0,
    this.failedRunsCount = 0,
    this.copiedBytes = 0,
  });

  static int _intValue(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static double _doubleValue(dynamic value, {double fallback = 0}) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static DateTime? _dateValue(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  factory Server.fromJson(Map<String, dynamic> json) {
    return Server(
      id: _intValue(json['id']),
      name: json['name']?.toString() ?? 'Server',
      hostname: json['hostname']?.toString() ?? 'unknown-host',
      ipAddress: json['ip_address']?.toString(),
      status: json['status']?.toString() ?? 'active',
      diskTotalBytes: json['disk_total_bytes'] == null ? null : _intValue(json['disk_total_bytes']),
      diskUsedBytes: json['disk_used_bytes'] == null ? null : _intValue(json['disk_used_bytes']),
      lastSyncAt: _dateValue(json['last_sync_at']),
      riskScore: json['risk_score'] == null ? null : _doubleValue(json['risk_score']),
      riskLabel: json['risk_label']?.toString(),
      syncRunsCount: _intValue(json['sync_runs_count']),
      successfulRunsCount: _intValue(json['successful_runs_count']),
      failedRunsCount: _intValue(json['failed_runs_count']),
      copiedBytes: _doubleValue(json['copied_bytes']),
    );
  }

  bool get isCritical => status == 'critical';
  bool get isWarning => status == 'warning';
  Color get riskColor {
    if (riskScore == null) return Colors.grey;
    if (riskScore! >= 80) return Colors.red;
    if (riskScore! >= 55) return Colors.orange;
    if (riskScore! >= 30) return Colors.amber.shade700;
    return Colors.green;
  }
}
