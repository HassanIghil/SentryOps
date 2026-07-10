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
  });

  factory Server.fromJson(Map<String, dynamic> json) {
    return Server(
      id: json['id'] as int,
      name: json['name'] as String,
      hostname: json['hostname'] as String,
      ipAddress: json['ip_address'] as String?,
      status: json['status'] as String? ?? 'healthy',
      diskTotalBytes: json['disk_total_bytes'] as int?,
      diskUsedBytes: json['disk_used_bytes'] as int?,
      lastSyncAt: json['last_sync_at'] != null
          ? DateTime.tryParse(json['last_sync_at'] as String)
          : null,
      riskScore: json['risk_score'] != null
          ? (double.tryParse(json['risk_score'].toString()) ?? 0)
          : null,
      riskLabel: json['risk_label'] as String?,
    );
  }

  bool get isCritical => status == 'critical';
  bool get isWarning => status == 'warning';
  Color get riskColor {
    if (riskScore == null) return Colors.grey;
    if (riskScore! >= 70) return Colors.red;
    if (riskScore! >= 40) return Colors.orange;
    return Colors.green;
  }
}
