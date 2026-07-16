import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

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
    final canPop = ModalRoute.of(context)?.canPop ?? false;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: canPop
          ? AppBar(
              title: const Text('Alert Thresholds'),
              automaticallyImplyLeading: true,
            )
          : null,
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
                                Container(
                                  width: 80,
                                  height: 80,
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceContainerHighest,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: AppColors.outline.withValues(alpha: 0.3)),
                                  ),
                                  child: Icon(
                                    Icons.notifications_off_outlined,
                                    size: 40,
                                    color: AppColors.secondary,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                Text(
                                  'No Rules Configured',
                                  style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Tap the Add button below to define backup threshold parameters.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(color: AppColors.secondary, fontSize: 14, height: 1.4),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(20),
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
                          if (op == 'lt') {
                            opLabel = 'less than';
                          }
                          if (op == 'gt') {
                            opLabel = 'greater than';
                          }
                          if (op == 'lte') {
                            opLabel = 'less or equal';
                          }
                          if (op == 'gte') {
                            opLabel = 'greater or equal';
                          }
                          if (op == 'eq') {
                            opLabel = 'equal';
                          }

                          double displayVal = value.toDouble();
                          if (metric == 'volume_bytes') {
                            displayVal = displayVal / 1e9;
                          }

                          final accentColor = isAi ? Colors.purple : theme.colorScheme.primary;

                          return TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: Duration(milliseconds: 300 + (index * 50)),
                            curve: Curves.easeOut,
                            builder: (context, value, child) {
                              return Opacity(
                                opacity: value,
                                child: Transform.translate(
                                  offset: Offset(0, 8 * (1 - value)),
                                  child: child,
                                ),
                              );
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerLowest,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: AppColors.outline.withValues(alpha: 0.35)),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.outline.withValues(alpha: 0.08),
                                    blurRadius: 16,
                                    offset: const Offset(0, 4),
                                    spreadRadius: -2,
                                  ),
                                ],
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(20),
                                  onTap: () async {
                                    final result = await Navigator.pushNamed(
                                      context,
                                      '/thresholds/new',
                                      arguments: t,
                                    );
                                    if (result == true && mounted) {
                                      await _loadThresholds();
                                    }
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: (active ? accentColor : AppColors.outline).withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Icon(
                                            isAi ? Icons.auto_awesome : Icons.notifications_active_outlined,
                                            color: active ? accentColor : AppColors.outline,
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      serverId != null ? 'Server ID: $serverId' : 'Global Rule',
                                                      style: GoogleFonts.inter(
                                                        fontWeight: FontWeight.w600,
                                                        fontSize: 14,
                                                      ),
                                                    ),
                                                  ),
                                                  if (isAi)
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                      decoration: BoxDecoration(
                                                        color: Colors.purple.withValues(alpha: 0.12),
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: Text(
                                                        'AI',
                                                        style: GoogleFonts.inter(
                                                          color: Colors.purple.shade700,
                                                          fontSize: 10,
                                                          fontWeight: FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              Text(
                                                'Alert if $metricLabel is $opLabel ${displayVal.toStringAsFixed(1)} $unit',
                                                style: GoogleFonts.inter(
                                                  fontWeight: FontWeight.w500,
                                                  fontSize: 13,
                                                  color: AppColors.secondary,
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Row(
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color: active ? AppColors.success.withValues(alpha: 0.12) : AppColors.outline.withValues(alpha: 0.1),
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    child: Text(
                                                      active ? 'Active' : 'Paused',
                                                      style: GoogleFonts.inter(
                                                        color: active ? AppColors.success : AppColors.outline,
                                                        fontSize: 11,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 20),
                                          tooltip: 'Delete rule',
                                          onPressed: () => _deleteThreshold(t['id']),
                                          padding: const EdgeInsets.all(8),
                                          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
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