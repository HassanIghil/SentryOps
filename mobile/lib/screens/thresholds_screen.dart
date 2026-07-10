import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';

class ThresholdsScreen extends StatefulWidget {
  const ThresholdsScreen({super.key});
  @override
  State<ThresholdsScreen> createState() => _ThresholdsScreenState();
}

class _ThresholdsScreenState extends State<ThresholdsScreen> with SingleTickerProviderStateMixin {
  List<Map<String, dynamic>> _thresholds = [];
  bool _loading = true;
  late final AnimationController _animController;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnimation = CurvedAnimation(parent: _animController, curve: Curves.easeIn);
    _loadThresholds();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _loadThresholds() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
    });
    try {
      final api = context.read<ApiService>();
      final list = await api.getThresholds();
      if (!mounted) return;
      setState(() {
        _thresholds = list;
        _loading = false;
      });
      _animController.forward(from: 0.0);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _deleteThreshold(int id) async {
    final api = context.read<ApiService>();
    final messenger = ScaffoldMessenger.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Rule?'),
        content: const Text('Are you sure you want to permanently delete this alert threshold rule?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await api.deleteThreshold(id);
        _loadThresholds();
      } catch (e) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Failed to delete threshold rule')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadThresholds,
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: _thresholds.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.notifications_off_outlined,
                                  size: 72,
                                  color: theme.colorScheme.secondary.withOpacity(0.4),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'No Rules Configured',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Tap the Add button below to define backup threshold parameters.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _thresholds.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final t = _thresholds[index];
                          final int? serverId = t['server_id'] as int?;
                          final String metric = t['metric'] ?? 'volume_bytes';
                          final String op = t['operator'] ?? 'lt';
                          final num value = num.tryParse(t['value'].toString()) ?? 0;
                          final bool active = t['is_active'] as bool? ?? true;
                          final bool isAi = t['ai_recommended'] as bool? ?? false;

                          // Nice display mappings
                          String metricLabel = metric;
                          String unit = '';
                          if (metric == 'volume_bytes') {
                            metricLabel = 'Backup Volume';
                            unit = 'GB';
                          } else if (metric == 'duration_seconds') {
                            metricLabel = 'Sync Duration';
                            unit = 'sec';
                          } else if (metric == 'disk_free_percent') {
                            metricLabel = 'Disk Free Space';
                            unit = '%';
                          }

                          String opLabel = op;
                          if (op == 'lt') opLabel = 'less than';
                          if (op == 'gt') opLabel = 'greater than';
                          if (op == 'lte') opLabel = 'less or equal';
                          if (op == 'gte') opLabel = 'greater or equal';
                          if (op == 'eq') opLabel = 'equal';

                          double displayVal = value.toDouble();
                          if (metric == 'volume_bytes') {
                            displayVal = displayVal / 1e9;
                          }

                          return Card(
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: isAi
                                  ? BorderSide(color: Colors.purple.withOpacity(0.3), width: 1)
                                  : BorderSide(color: Colors.grey.shade200, width: 1),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: (active
                                              ? (isAi ? Colors.purple : theme.colorScheme.primary)
                                              : Colors.grey)
                                          .withOpacity(0.08),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      isAi ? Icons.auto_awesome : Icons.notifications_active_outlined,
                                      color: active
                                          ? (isAi ? Colors.purple.shade700 : theme.colorScheme.primary)
                                          : Colors.grey,
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              serverId != null ? 'Server ID: $serverId' : 'Global Scope',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: Colors.grey.shade800,
                                              ),
                                            ),
                                            if (isAi) ...[
                                              const SizedBox(width: 8),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: Colors.purple.shade50,
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  'AI RECOMMENDED',
                                                  style: TextStyle(
                                                    color: Colors.purple.shade700,
                                                    fontSize: 8,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Alert if $metricLabel is $opLabel ${displayVal.toStringAsFixed(1)} $unit',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          active ? 'Active & monitoring' : 'Rule paused',
                                          style: TextStyle(
                                            color: active ? Colors.green.shade700 : Colors.grey,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                                    tooltip: 'Delete rule',
                                    onPressed: () => _deleteThreshold(t['id']),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
    );
  }
}