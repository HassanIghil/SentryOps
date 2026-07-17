import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/alert_threshold.dart';
import '../providers/servers_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class ThresholdFormScreen extends StatefulWidget {
  final AlertThreshold? threshold;
  final Map<String, dynamic>? preset;
  const ThresholdFormScreen({super.key, this.threshold, this.preset});

  @override
  State<ThresholdFormScreen> createState() => _ThresholdFormScreenState();
}

String _presetValueText(Map<String, dynamic>? preset) {
  final value = preset?['value'];
  if (value == null) {
    return '';
  }
  return value.toString();
}

String? _presetString(Map<String, dynamic>? preset, String key) {
  final value = preset?[key];
  if (value == null) {
    return null;
  }
  return value.toString();
}

int? _presetInt(Map<String, dynamic>? preset, String key) {
  final value = preset?[key];
  if (value == null) {
    return null;
  }
  return int.tryParse(value.toString());
}

class _ThresholdFormScreenState extends State<ThresholdFormScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  late String _metric;
  late String _operator;
  late TextEditingController _valueController;
  late bool _isActive;
  int? _selectedServerId;

  bool _saving = false;

  static const _metrics = [
    {'value': 'volume_bytes', 'label': 'Backup Volume (Bytes)'},
    {'value': 'duration_seconds', 'label': 'Sync Duration (Seconds)'},
    {'value': 'disk_free_percent', 'label': 'Disk Free Space (%)'},
    {'value': 'failure_rate', 'label': 'Failure Rate (%)'},
  ];

  static const _operators = [
    {'value': 'lt', 'label': '<  Less Than'},
    {'value': 'gt', 'label': '>  Greater Than'},
    {'value': 'lte', 'label': '≤  Less Than or Equal'},
    {'value': 'gte', 'label': '≥  Greater Than or Equal'},
    {'value': 'eq', 'label': '=  Equal To'},
  ];

  late final AnimationController _animController;
  late final Animation<double> _fadeAnimation;
  bool _hasAnimated = false;

  @override
  void initState() {
    super.initState();
    final t = widget.threshold;
    final preset = widget.preset;
    _metric = t?.metric ?? _presetString(preset, 'metric') ?? 'volume_bytes';
    _operator = t?.operator ?? _presetString(preset, 'operator') ?? 'lt';
    _valueController = TextEditingController(
      text: t?.value.toString() ?? _presetValueText(preset),
    );
    _isActive = t?.isActive ?? true;
    _selectedServerId = t?.serverId ?? _presetInt(preset, 'server_id');

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeIn,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<ServersProvider>();
      if (!provider.hasLoadedOnce) {
        provider.loadData();
      }
    });
  }

  @override
  void dispose() {
    _valueController.dispose();
    _animController.dispose();
    super.dispose();
  }

  void _maybeForwardAnimation(bool hasData) {
    if (!_hasAnimated && hasData) {
      _hasAnimated = true;
      _animController.forward(from: 0.0);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedServerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a server first.')),
      );
      return;
    }

    setState(() => _saving = true);
    final api = context.read<ApiService>();
    final data = {
      'server_id': _selectedServerId,
      'metric': _metric,
      'operator': _operator,
      'value': double.parse(_valueController.text),
      'is_active': _isActive,
    };

    try {
      if (widget.threshold?.id != null) {
        await api.updateThreshold(widget.threshold!.id!, data);
      } else {
        await api.createThreshold(data);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red.shade800,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEdit = widget.threshold != null;
    final serversProvider = context.watch<ServersProvider>();
    final servers = serversProvider.servers;
    final loadingServers =
        serversProvider.isLoading && !serversProvider.hasLoadedOnce;

    _maybeForwardAnimation(!loadingServers && serversProvider.hasLoadedOnce);

    if (_selectedServerId == null && servers.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _selectedServerId = servers.first.id;
          });
        }
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Alert Rule' : 'Create Alert Rule'),
        elevation: 0,
        backgroundColor: AppColors.surfaceContainerLowest,
        foregroundColor: AppColors.onSurface,
      ),
      backgroundColor: AppColors.background,
      body: loadingServers
          ? const Center(child: CircularProgressIndicator())
          : FadeTransition(
              opacity: _fadeAnimation,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24.0),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.outline.withValues(alpha: 0.3)),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.outline.withValues(alpha: 0.08),
                              blurRadius: 24,
                              offset: const Offset(0, 12),
                              spreadRadius: -8,
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Alert Conditions',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Set the guardrails that keep backups and servers within healthy bounds.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppColors.secondary,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'Target Server',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<int>(
                              value: _selectedServerId,
                              isExpanded: true,
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.dns),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                              items: servers.map((s) {
                                return DropdownMenuItem<int>(
                                  value: s.id,
                                  child: Text(
                                    '${s.name} (${s.hostname})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: _saving ? null : (v) => setState(() => _selectedServerId = v),
                              validator: (v) => v == null ? 'Server is required' : null,
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'Condition Metric',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              value: _metric,
                              isExpanded: true,
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.speed),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                              items: _metrics.map((m) {
                                return DropdownMenuItem<String>(
                                  value: m['value'],
                                  child: Text(m['label']!),
                                );
                              }).toList(),
                              onChanged: _saving ? null : (v) => setState(() => _metric = v!),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'Condition Operator',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              value: _operator,
                              isExpanded: true,
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.compare_arrows),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                              items: _operators.map((o) {
                                return DropdownMenuItem<String>(
                                  value: o['value'],
                                  child: Text(o['label']!),
                                );
                              }).toList(),
                              onChanged: _saving ? null : (v) => setState(() => _operator = v!),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'Threshold Value',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _valueController,
                              enabled: !_saving,
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.edit),
                                hintText: 'Enter numerical threshold value',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'Required';
                                }
                                if (double.tryParse(v) == null) {
                                  return 'Must be a valid number';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),
                            Container(
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: SwitchListTile(
                                title: const Text(
                                  'Active Rule',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: const Text(
                                  'Deactivating will pause alert evaluations',
                                ),
                                value: _isActive,
                                onChanged: _saving ? null : (v) => setState(() => _isActive = v),
                                secondary: Icon(
                                  _isActive ? Icons.check_circle : Icons.pause_circle_filled,
                                  color: _isActive ? Colors.green : Colors.grey,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        height: 54,
                        child: FilledButton(
                          onPressed: _saving ? null : _save,
                          style: FilledButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 2,
                          ),
                          child: _saving
                              ? const CircularProgressIndicator(color: Colors.white)
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.save),
                                    const SizedBox(width: 8),
                                    Text(
                                      isEdit ? 'Update Alert Rule' : 'Save Alert Rule',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
