import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/server.dart';
import '../providers/insights_provider.dart';
import '../providers/servers_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  final Set<String> _busy = <String>{};
  final Set<String> _suppressedAnomalyKeys = <String>{};
  final Set<int> _expandedAnomalies = <int>{};

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<InsightsProvider>().loadData();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  List<Map<String, dynamic>> _list(dynamic value) =>
      value is List
          ? value.whereType<Map>().map(Map<String, dynamic>.from).toList()
          : <Map<String, dynamic>>[];

  int _int(dynamic value) =>
      value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;

  double _double(dynamic value) =>
      value is num
          ? value.toDouble()
          : double.tryParse(value?.toString() ?? '') ?? 0;

  String _string(dynamic value, [String? fallback]) {
    final l10n = AppLocalizations.of(context);
    return value?.toString().trim().isNotEmpty == true
        ? value.toString()
        : fallback ?? l10n.unknown;
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'critical':
        return AppColors.error;
      case 'warning':
      case 'watch':
        return Colors.orange.shade700;
      default:
        return AppColors.success;
    }
  }

  Color _riskColor(double risk) {
    if (risk >= 65) return AppColors.error;
    if (risk >= 30) return Colors.orange.shade700;
    return AppColors.success;
  }

  String _relativeTime(dynamic value) {
    final l10n = AppLocalizations.of(context);
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return l10n.noRecentObservation;
    final delta = DateTime.now().difference(date);
    if (delta.inMinutes < 1) return l10n.justNow;
    if (delta.inHours < 1) return l10n.mAgo(delta.inMinutes);
    if (delta.inDays < 1) return l10n.hAgo(delta.inHours);
    return l10n.dAgo(delta.inDays);
  }

  String _metricLabel(String metric) => metric
      .replaceAll('_', ' ')
      .split(' ')
      .map(
        (part) =>
            part.isEmpty
                ? part
                : '${part[0].toUpperCase()}${part.substring(1)}',
      )
      .join(' ');

  Future<void> _refresh() async {
    await context.read<InsightsProvider>().loadData(forceRefresh: true);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<InsightsProvider>(
      builder: (context, provider, _) {
        final l10n = AppLocalizations.of(context);
        if (provider.isLoading && provider.data.isEmpty) {
          return _loadingState();
        }
        if (provider.error != null && provider.data.isEmpty) {
          return _errorState(provider.error!);
        }

        final data = provider.data;
        if (data.isNotEmpty &&
            !_controller.isAnimating &&
            _controller.value == 0) {
          _controller.forward();
        }
        final summary = _map(data['summary']);
        final servers = _list(data['priority_servers'])..sort(
          (a, b) =>
              _double(b['risk_score']).compareTo(_double(a['risk_score'])),
        );
        final suggestions =
            _list(data['threshold_suggestions']).take(4).toList();
        final anomalies = _list(data['anomalies'])..sort(
          (a, b) =>
              _double(b['confidence']).compareTo(_double(a['confidence'])),
        );
        final forecast = _list(data['volume_forecast']);
        final projections = _list(data['disk_usage_projection']);
        final status = _string(summary['status'], 'stable');
        // Derive mutually exclusive buckets from the priority list itself so
        // healthy + atRisk + critical always equals the number of servers
        // (backend at_risk_servers counts risk >= 30 including critical).
        final criticalCount = servers
            .where((s) => _double(s['risk_score']) >= 80)
            .length;
        final atRiskCount = servers
            .where(
              (s) =>
                  _double(s['risk_score']) >= 30 &&
                  _double(s['risk_score']) < 80,
            )
            .length;
        final healthyCount = servers
            .where((s) => _double(s['risk_score']) < 30)
            .length;

        return RefreshIndicator(
          onRefresh: _refresh,
          color: AppColors.tertiary,
          child: FadeTransition(
            opacity: _fade,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                _header(summary, status),
                const SizedBox(height: 14),
                _summaryCards(
                  healthyCount,
                  atRiskCount,
                  criticalCount,
                ),
                const SizedBox(height: 22),
                _sectionHeader('Priority Servers', Icons.warning_amber_rounded),
                const SizedBox(height: 10),
                if (servers.isEmpty)
                  _emptyState(
                    'All servers healthy, no action needed',
                    Icons.check_circle_outline,
                    AppColors.success,
                  )
                else
                  ...servers.take(5).map(_serverCard),
                const SizedBox(height: 22),
                _sectionHeader('Recommended Thresholds', Icons.tune),
                const SizedBox(height: 10),
                if (suggestions.isEmpty)
                  _emptyState(
                    l10n.need14Days,
                    Icons.info_outline,
                    AppColors.secondary,
                  )
                else
                  ...suggestions.map(_thresholdCard),
                const SizedBox(height: 22),
                _sectionHeader(l10n.detectedAnomalies, Icons.radar),
                const SizedBox(height: 10),
                if (anomalies.isEmpty)
                  _emptyState(
                    l10n.noAnomalies,
                    Icons.check_circle_outline,
                    AppColors.success,
                  )
                else
                  ...anomalies
                      .where((a) =>
                          !_suppressedAnomalyKeys
                              .contains('${a['server_id']}_${a['metric']}'))
                      .take(4)
                      .toList()
                      .asMap()
                      .entries
                      .map((entry) => _anomalyCard(entry.key, entry.value)),
                const SizedBox(height: 22),
                _sectionHeader(l10n.forecastPressure, Icons.trending_up),
                const SizedBox(height: 10),
                _forecastSection(forecast, projections),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _loadingState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: List.generate(
        6,
        (index) => Container(
          height: index == 0 ? 120 : 92,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _errorState(String error) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: AppColors.error,
            ),
            const SizedBox(height: 12),
            Text(
              l10n.aiServiceOffline,
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              error,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              label: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(Map<String, dynamic> summary, String status) {
    final l10n = AppLocalizations.of(context);
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outlineVariant),
        boxShadow: ambientShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome,
                color: AppColors.tertiary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                l10n.aiInsights,
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              _badge(status.toUpperCase(), color),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            _string(summary['headline'], l10n.aiMonitoring),
            style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            _string(
              summary['subheadline'],
              l10n.aiAnalyzing,
            ),
            style: GoogleFonts.inter(color: AppColors.secondary, height: 1.35),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.verified_outlined,
                size: 16,
                color: AppColors.tertiary,
              ),
              const SizedBox(width: 6),
              Text(
                l10n.confidenceLabel('${_int(summary['confidence'])}'),
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.tertiary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryCards(int healthy, int atRisk, int critical) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: _statCard(
            l10n.healthy,
            healthy,
            Icons.check_circle_outline,
            AppColors.success,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _statCard(
            l10n.atRisk,
            atRisk,
            Icons.warning_amber_rounded,
            Colors.orange.shade700,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _statCard(
            l10n.critical,
            critical,
            Icons.error_outline,
            AppColors.error,
          ),
        ),
      ],
    );
  }

  Widget _statCard(String label, int value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(
            '$value',
            style: GoogleFonts.inter(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(fontSize: 11, color: AppColors.secondary),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 19, color: AppColors.tertiary),
        const SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }

  Widget _serverCard(Map<String, dynamic> server) {
    final l10n = AppLocalizations.of(context);
    final id = _int(server['server_id']);
    final risk = _double(server['risk_score']);
    final color = _riskColor(risk);
    final signals = _list(server['signals']);
    final signal = signals.isNotEmpty ? signals.first : <String, dynamic>{};
    final key = 'server-$id';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outlineVariant),
        boxShadow: ambientShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  _string(server['hostname'], l10n.serverLabel('$id')),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 8),
              _badge(
                '${risk.toStringAsFixed(0)}% ${risk >= 80
                    ? 'CRITICAL'
                    : risk >= 55
                    ? 'HIGH'
                    : risk >= 30
                    ? 'MEDIUM'
                    : 'LOW'}',
                color,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              Text(
                _relativeTime(server['last_seen']),
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.secondary,
                ),
              ),
              Text(
                '${_int(server['anomaly_count'])} anomalies',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.secondary,
                ),
              ),
              if (_int(server['failed_count']) > 0)
                Text(
                  '${_int(server['failed_count'])} failed',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          if (signal.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  _signalIcon(_string(signal['kind'])),
                  size: 17,
                  color: color,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    '${_string(signal['label'], l10n.signalLabel)}: ${_string(signal['detail'], l10n.reviewTelemetry)}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
if (_appliedStatus(server) == 'applied')
            _badge(l10n.applied, AppColors.success)
          else if (_appliedStatus(server) == 'ignored')
            _badge(l10n.suppressed, AppColors.error)
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed:
                      _busy.contains(key) ? null : () => _createAlert(server),
                  icon:
                      _busy.contains(key)
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.add_alert, size: 16),
                  label: Text(l10n.applyAlert),
                ),
                OutlinedButton(
                  onPressed:
                      _busy.contains(key)
                          ? null
                          : () => _suppressAlert(server),
                  child: Text(l10n.suppress),
                ),
                TextButton(
                  onPressed: () => _openDetails(server),
                  child: Text(l10n.details),
                ),
              ],
            ),
        ],
      ),
    );
  }

  IconData _signalIcon(String kind) =>
      kind == 'threshold' ? Icons.tune : Icons.show_chart;

  Widget _thresholdCard(Map<String, dynamic> suggestion) {
    final l10n = AppLocalizations.of(context);
    final confidence = _double(suggestion['confidence']);
    final serverId = _int(suggestion['server_id']);
    final color =
        confidence >= .8
            ? AppColors.success
            : confidence >= .5
            ? Colors.orange.shade700
            : AppColors.error;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _string(suggestion['hostname'], l10n.serverLabel(serverId.toString())),
                  style: GoogleFonts.inter(fontWeight: FontWeight.w800),
                ),
              ),
              _badge('${(confidence * 100).toStringAsFixed(0)}%', color),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${_metricLabel(_string(suggestion['metric']))}: ${_string(suggestion['operator'], 'less_than')} ${_string(suggestion['value'])}',
            style: GoogleFonts.inter(color: AppColors.secondary),
          ),
          const SizedBox(height: 10),
          if (_string(suggestion['status'], 'pending') == 'applied')
            Align(
              alignment: Alignment.centerRight,
              child: _badge(l10n.applied, AppColors.success),
            )
          else
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => _openThreshold(suggestion),
                icon: const Icon(Icons.add, size: 16),
                label: Text(l10n.createRule),
              ),
            ),
        ],
      ),
    );
  }

  Widget _anomalyCard(int index, Map<String, dynamic> anomaly) {
    final l10n = AppLocalizations.of(context);
    final confidence = _double(anomaly['confidence']);
    final color =
        confidence >= .8
            ? AppColors.success
            : confidence >= .5
            ? Colors.orange.shade700
            : AppColors.error;
    final expanded = _expandedAnomalies.contains(index);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _metricLabel(_string(anomaly['metric'], l10n.anomaly)),
                  style: GoogleFonts.inter(fontWeight: FontWeight.w800),
                ),
              ),
              _badge('${(confidence * 100).toStringAsFixed(0)}%', color),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _string(anomaly['reason'], l10n.statisticalAnomaly),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(color: AppColors.secondary),
          ),
          if (expanded) ...[
            const SizedBox(height: 8),
            Text(
              l10n.rootCause(_string(anomaly['root_cause'], l10n.noRootCause)),
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              TextButton.icon(
                onPressed:
                    () => setState(
                      () =>
                          expanded
                              ? _expandedAnomalies.remove(index)
                              : _expandedAnomalies.add(index),
                    ),
                icon: Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  size: 17,
                ),
                label: Text(expanded ? l10n.less : l10n.rootCauseTitle),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => _showSuppressSheet(anomaly),
                child: Text(l10n.suppress),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _forecastSection(
    List<Map<String, dynamic>> forecast,
    List<Map<String, dynamic>> projections,
  ) {
    final l10n = AppLocalizations.of(context);
    // Aggregate per-day totals across servers, capped at the last 15 days,
    // so 3 servers x N days never renders as 3N crammed bars.
    final totalsByDay = <String, double>{};
    for (final item in forecast) {
      final day = item['day']?.toString() ?? '';
      if (day.isEmpty) continue;
      totalsByDay[day] =
          (totalsByDay[day] ?? 0) +
          _double(item['volume'] ?? item['forecast_volume_bytes']);
    }
    final sortedDays = totalsByDay.keys.toList()..sort();
    final cappedDays =
        sortedDays.length > 15
            ? sortedDays.sublist(sortedDays.length - 15)
            : sortedDays;
    final dayLabels = [
      for (final d in cappedDays)
        d.length >= 10 ? '${d.substring(8, 10)}/${d.substring(5, 7)}' : d,
    ];
    final rawValues = [for (final d in cappedDays) totalsByDay[d]!];
    final barWidth =
        cappedDays.length <= 7
            ? 18.0
            : cappedDays.length <= 10
            ? 14.0
            : 10.0;
    final labelInterval =
        cappedDays.length <= 8 ? 1 : (cappedDays.length / 8).ceil();
    final disk =
        projections.isNotEmpty ? _double(projections.last['usage_percent']) : 0;

    if (rawValues.isEmpty && projections.isEmpty) {
      return _emptyState(
        l10n.forecastNeedsData,
        Icons.auto_graph,
        AppColors.secondary,
      );
    }

    final maxValue =
        rawValues.isEmpty ? 1.0 : rawValues.reduce((a, b) => a > b ? a : b);
    final (divisor, unit) = pickBytesUnit(maxValue);
    final values = rawValues.map((v) => v / divisor).toList();
    final maxY = maxValue <= 0 ? 1.0 : maxValue / divisor * 1.2;

    return Column(
      children: [
        if (values.isNotEmpty)
          Container(
            height: 140,
            padding: const EdgeInsets.fromLTRB(4, 20, 12, 4),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  right: 4,
                  child: Text(
                    '${(maxValue / divisor).toStringAsFixed(0)} $unit',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.tertiary,
                    ),
                  ),
                ),
                BarChart(
                  BarChartData(
                    maxY: maxY,
                    minY: 0,
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          interval: labelInterval.toDouble(),
                          getTitlesWidget: (value, meta) {
                            final i = value.toInt() - 1;
                            if (i < 0 || i >= dayLabels.length) {
                              return const SizedBox.shrink();
                            }
                            if (i % labelInterval != 0) {
                              return const SizedBox.shrink();
                            }
                            return Text(
                              dayLabels[i],
                              style: const TextStyle(fontSize: 10),
                            );
                          },
                        ),
                      ),
                    ),
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          final label =
                              groupIndex >= 0 &&
                                      groupIndex < dayLabels.length
                                  ? dayLabels[groupIndex]
                                  : 'D${group.x}';
                          return BarTooltipItem(
                            '$label\n${rod.toY.toStringAsFixed(0)} $unit',
                            const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          );
                        },
                      ),
                    ),
                    barGroups:
                        values.asMap().entries.map((entry) {
                          return BarChartGroupData(
                            x: entry.key + 1,
                            barRods: [
                              BarChartRodData(
                                toY: entry.value,
                                width: barWidth,
                                color: AppColors.tertiary,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ],
                          );
                        }).toList(),
                  ),
                ),
              ],
            ),
          ),
        if (projections.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.diskPressure,
                  style: GoogleFonts.inter(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: (disk / 100).clamp(0, 1).toDouble(),
                  minHeight: 10,
                  color:
                      disk > 85
                          ? AppColors.error
                          : disk > 60
                          ? Colors.orange.shade700
                          : AppColors.success,
                  backgroundColor: AppColors.surfaceContainerHigh,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.projectedUsage(disk.toStringAsFixed(0)),
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.secondary,
                  ),
                ),
                if (disk > 80) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 18,
                          color: Colors.orange,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            l10n.disk80Warning,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: Colors.orange.shade800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          Navigator.pushNamed(context, '/thresholds/new'),
                      icon: const Icon(Icons.expand, size: 16),
                      label: Text(l10n.planExpansion),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _emptyState(String message, IconData icon, Color color) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Row(
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: GoogleFonts.inter(color: AppColors.secondary),
          ),
        ),
      ],
    ),
  );

  Widget _badge(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: GoogleFonts.inter(
        fontSize: 10,
        fontWeight: FontWeight.w800,
        color: color,
      ),
    ),
  );

  String _appliedStatus(Map<String, dynamic> server) {
    final id = _int(server['server_id']);
    final suggestions = _list(
      context.read<InsightsProvider>().data['threshold_suggestions'],
    );
    for (final suggestion in suggestions) {
      if (_int(suggestion['server_id']) == id) {
        return _string(suggestion['status'], 'pending');
      }
    }
    return 'pending';
  }

  Future<void> _suppressAlert(Map<String, dynamic> server) async {
    final l10n = AppLocalizations.of(context);
    final id = _int(server['server_id']);
    final key = 'server-$id';
    final suggestions = _list(
      context.read<InsightsProvider>().data['threshold_suggestions'],
    );
    Map<String, dynamic>? suggestion;
    for (final candidate in suggestions) {
      if (_int(candidate['server_id']) == id) {
        suggestion = candidate;
        break;
      }
    }
    final recId = _string(suggestion?['recommendation_id'], '');
    if (recId.isEmpty) {
      _snack(l10n.noRecommendation);
      return;
    }
    setState(() => _busy.add(key));
    try {
      final provider = context.read<InsightsProvider>();
      final ok = await provider.ignoreRecommendation(recId);
      if (mounted) {
        _snack(ok ? l10n.recommendationSuppressed : l10n.couldNotSuppress);
      }
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  Future<void> _createAlert(Map<String, dynamic> server) async {
    final l10n = AppLocalizations.of(context);
    final id = _int(server['server_id']);
    final key = 'server-$id';
    final suggestions = _list(
      context.read<InsightsProvider>().data['threshold_suggestions'],
    );
    Map<String, dynamic>? suggestion;
    for (final candidate in suggestions) {
      if (_int(candidate['server_id']) == id) {
        suggestion = candidate;
        break;
      }
    }
    if (suggestion == null) {
      _snack(l10n.noThresholdRecommendation);
      return;
    }
    setState(() => _busy.add(key));
    try {
      final provider = context.read<InsightsProvider>();
      final ok = await provider.applyRecommendation(
        _string(suggestion['recommendation_id'], 'server-$id'),
        suggestion,
      );
      if (mounted) {
        _snack(
          ok ? l10n.alertRuleCreated : l10n.couldNotCreateAlert,
        );
      }
    } catch (error) {
      if (mounted) _snack(l10n.couldNotCreateAlertError('$error'));
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  Future<void> _openThreshold(Map<String, dynamic> item) async {
    final created = await Navigator.pushNamed(
      context,
      '/thresholds/new',
      arguments: {
        'server_id': _int(item['server_id']),
        'metric': item['metric'],
        'operator': item['operator'],
        'value': item['value'],
        'recommendation_id': item['recommendation_id'],
      },
    );
    final recId = _string(item['recommendation_id'], '');
    if (created == true && recId.isNotEmpty && mounted) {
      await context
          .read<InsightsProvider>()
          .applyRecommendation(recId, item);
    }
  }

  void _openDetails(Map<String, dynamic> item) {
    final id = _int(item['server_id']);
    final cached = context.read<ServersProvider>().findById(id);
    Navigator.pushNamed(
      context,
      '/server-detail',
      arguments: cached ??
          Server(
            id: id,
            name: _string(item['hostname']),
            hostname: _string(item['hostname']),
            status: _string(item['latest_status'], 'active'),
          ),
    );
  }

  Future<void> _showSuppressSheet(Map<String, dynamic> item) async {
    final l10n = AppLocalizations.of(context);
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _SuppressReasonSheet(),
    );
    if (reason != null && reason.isNotEmpty && mounted) {
      setState(() {
        final key = '${item['server_id']}_${item['metric']}';
        _busy.add(key);
      });
      try {
        await context.read<ApiService>().whitelistAnomaly(
          _int(item['server_id']),
          _string(item['metric'], 'server_signal'),
          'eq',
          0.0,
          reason,
        );
        if (mounted) {
          setState(() {
            final key = '${item['server_id']}_${item['metric']}';
            _suppressedAnomalyKeys.add(key);
          });
          _snack(l10n.signalSuppressed);
        }
      } catch (error) {
        if (mounted) _snack(l10n.suppressError('$error'));
      } finally {
        if (mounted) {
          setState(() {
            _busy.remove('${item['server_id']}_${item['metric']}');
          });
        }
      }
    }
  }

  void _snack(String message) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
}

/// Suppress-reason bottom sheet.
///
/// Owns its [TextEditingController] and disposes it in [State.dispose],
/// which runs only after the sheet's exit animation has unmounted the
/// subtree. Disposing right after `showModalBottomSheet` resolves crashes
/// with "used after being disposed" because the TextField is still being
/// rebuilt during the exit animation.
class _SuppressReasonSheet extends StatefulWidget {
  const _SuppressReasonSheet();

  @override
  State<_SuppressReasonSheet> createState() => _SuppressReasonSheetState();
}

class _SuppressReasonSheetState extends State<_SuppressReasonSheet> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 18,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.suppressSignal,
            style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _controller,
            autofocus: true,
            decoration: InputDecoration(
              labelText: l10n.reason,
              hintText: l10n.whyIgnored,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.pop(context, _controller.text.trim()),
            child: Text(l10n.suppress),
          ),
        ],
      ),
    );
  }
}
