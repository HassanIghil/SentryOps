import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/generated/app_localizations.dart';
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
  late String _unit;
  late bool _isActive;
  int? _selectedServerId;

  bool _saving = false;

  static const _metrics = [
    {'value': 'volume_bytes'},
    {'value': 'duration_seconds'},
    {'value': 'disk_free_percent'},
    {'value': 'failure_rate'},
  ];

  static const _operators = [
    {'value': 'lt'},
    {'value': 'gt'},
    {'value': 'lte'},
    {'value': 'gte'},
    {'value': 'eq'},
  ];

  static const _units = [
    {'value': 'B', 'label': 'Bytes'},
    {'value': 'KB', 'label': 'KB'},
    {'value': 'MB', 'label': 'MB'},
    {'value': 'GB', 'label': 'GB'},
    {'value': 'TB', 'label': 'TB'},
  ];

  static double _unitMultiplier(String unit) {
    switch (unit) {
      case 'KB':
        return 1024;
      case 'MB':
        return 1024 * 1024;
      case 'GB':
        return 1024 * 1024 * 1024;
      case 'TB':
        return 1024 * 1024 * 1024 * 1024;
      default:
        return 1;
    }
  }

  static String _pickUnit(double bytes) {
    if (bytes >= 1024 * 1024 * 1024 * 1024) return 'TB';
    if (bytes >= 1024 * 1024 * 1024) return 'GB';
    if (bytes >= 1024 * 1024) return 'MB';
    if (bytes >= 1024) return 'KB';
    return 'B';
  }

  static String _formatNumber(double value) {
    final text = value.toStringAsFixed(value == value.roundToDouble() ? 0 : 2);
    return text.replaceAll(RegExp(r'\.00$'), '');
  }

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
    final rawValue = t?.value ?? _presetString(preset, 'value');
    _unit = 'GB';
    if (_metric == 'volume_bytes' && rawValue != null) {
      final bytes = num.tryParse(rawValue.toString())?.toDouble() ?? 0;
      _unit = _pickUnit(bytes.abs());
      final converted = bytes / _unitMultiplier(_unit);
      _valueController = TextEditingController(text: _formatNumber(converted));
    } else {
      _valueController = TextEditingController(
        text: rawValue?.toString() ?? '',
      );
    }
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

  String _metricLabel(String value) {
    final l10n = AppLocalizations.of(context);
    switch (value) {
      case 'volume_bytes':
        return l10n.backupVolumeMetric;
      case 'duration_seconds':
        return l10n.syncDurationSeconds;
      case 'disk_free_percent':
        return l10n.diskFreePercent;
      case 'failure_rate':
        return l10n.failureRate;
      default:
        return value;
    }
  }

  String _operatorLabel(String value) {
    final l10n = AppLocalizations.of(context);
    switch (value) {
      case 'lt':
        return l10n.opLt;
      case 'gt':
        return l10n.opGt;
      case 'lte':
        return l10n.opLte;
      case 'gte':
        return l10n.opGte;
      case 'eq':
        return l10n.opEq;
      default:
        return value;
    }
  }

  Widget _bytesPreview(ThemeData theme) {
    final parsed = double.tryParse(_valueController.text);
    final rawBytes = parsed == null ? null : parsed * _unitMultiplier(_unit);
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        rawBytes == null
            ? AppLocalizations.of(context).storedAsBytes
            : AppLocalizations.of(context)
                .equalsBytes(_formatNumber(rawBytes)),
        style: theme.textTheme.bodySmall?.copyWith(
          color: AppColors.secondary,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedServerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                AppLocalizations.of(context).selectServerFirst)),
      );
      return;
    }

    setState(() => _saving = true);
    final api = context.read<ApiService>();
    var value = double.parse(_valueController.text);
    if (_metric == 'volume_bytes') {
      value = value * _unitMultiplier(_unit);
    }
    final data = {
      'server_id': _selectedServerId,
      'metric': _metric,
      'operator': _operator,
      'value': value,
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
            content: Text(
                AppLocalizations.of(context).errorColon('$e')),
            backgroundColor: Colors.red.shade800,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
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
        title: Text(
            isEdit ? l10n.editAlertRule : l10n.createAlertRule),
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
                              l10n.alertConditions,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              l10n.conditionsSubtitle,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppColors.secondary,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              l10n.targetServer,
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
                              validator: (v) => v == null ? l10n.serverRequired : null,
                            ),
                            const SizedBox(height: 20),
                            Text(
                              l10n.conditionMetric,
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
                                  child: Text(_metricLabel(m['value']!)),
                                );
                              }).toList(),
                              onChanged: _saving ? null : (v) {
                                setState(() {
                                  _metric = v!;
                                  if (_metric == 'volume_bytes') {
                                    _unit = 'GB';
                                  }
                                });
                              },
                            ),
                            const SizedBox(height: 20),
                            Text(
                              l10n.conditionOperator,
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
                                  child: Text(_operatorLabel(o['value']!)),
                                );
                              }).toList(),
                              onChanged: _saving ? null : (v) => setState(() => _operator = v!),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              l10n.thresholdValue,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _valueController,
                                    enabled: !_saving,
                                    decoration: InputDecoration(
                                      prefixIcon: const Icon(Icons.edit),
                                      hintText: l10n.enterThresholdHint,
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
                                        return l10n.required;
                                      }
                                      if (double.tryParse(v) == null) {
                                        return l10n.mustBeNumber;
                                      }
                                      if (double.tryParse(v)! < 0) {
                                        return l10n.zeroOrGreater;
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                if (_metric == 'volume_bytes') ...[
                                  const SizedBox(width: 10),
                                  SizedBox(
                                    width: 110,
                                    child: DropdownButtonFormField<String>(
                                      value: _unit,
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                        contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 12,
                                        ),
                                      ),
                                      items: _units.map((u) {
                                        return DropdownMenuItem<String>(
                                          value: u['value'],
                                          child: Text(u['label']!),
                                        );
                                      }).toList(),
                                      onChanged: _saving ? null : (v) => setState(() => _unit = v!),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (_metric == 'volume_bytes') ...[
                              const SizedBox(height: 8),
                              _bytesPreview(theme),
                            ],
                            const SizedBox(height: 20),
                            Container(
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: SwitchListTile(
                                title: Text(
                                  l10n.activeRule,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(
                                  l10n.deactivatePauses,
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
                                      isEdit
                                          ? l10n.updateAlertRule
                                          : l10n.saveAlertRule,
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
