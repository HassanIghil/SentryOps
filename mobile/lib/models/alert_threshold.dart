class AlertThreshold {
  final int? id;
  final int? serverId;
  final String metric;
  final String operator;
  final double value;
  final bool isActive;
  final bool aiRecommended;

  AlertThreshold({
    this.id,
    this.serverId,
    required this.metric,
    required this.operator,
    required this.value,
    this.isActive = true,
    this.aiRecommended = false,
  });

  factory AlertThreshold.fromJson(Map<String, dynamic> json) {
    return AlertThreshold(
      id: json['id'] as int?,
      serverId: json['server_id'] as int?,
      metric: json['metric'] as String? ?? 'volume_bytes',
      operator: json['operator'] as String? ?? 'lt',
      value: double.tryParse(json['value'].toString()) ?? 0,
      isActive: json['is_active'] as bool? ?? true,
      aiRecommended: json['ai_recommended'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        if (serverId != null) 'server_id': serverId,
        'metric': metric,
        'operator': operator,
        'value': value,
        'is_active': isActive,
        'ai_recommended': aiRecommended,
      };
}
