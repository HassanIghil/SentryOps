import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/server.dart';
import '../models/sync_log.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class ServerDetailScreen extends StatefulWidget {
  const ServerDetailScreen({super.key, required this.server});
  final Server server;

  @override
  State<ServerDetailScreen> createState() => _ServerDetailScreenState();
}

class _ServerDetailScreenState extends State<ServerDetailScreen> with SingleTickerProviderStateMixin {
  List<SyncLog> _syncLogs = [];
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
    _loadData();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final api = context.read<ApiService>();
      final logsJson = await api.getServerSyncLogs(widget.server.id);
      if (!mounted) return;
      setState(() {
        _syncLogs = logsJson.map((j) => SyncLog.fromJson(j)).toList();
        _loading = false;
      });
      _animController.forward(from: 0.0);
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.server;
    final Color stColor = s.isCritical
        ? AppColors.error
        : s.isWarning
            ? Colors.orange.shade700
            : AppColors.success;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.name),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    // ── Server Header ──
                    _header(s, stColor),
                    const SizedBox(height: 24),

                    // ── Metrics Grid ──
                    _metricsGrid(s),
                    const SizedBox(height: 24),

                    // ── History Chart ──
                    if (_syncLogs.isNotEmpty) ...[
                      _historyChart(),
                      const SizedBox(height: 24),
                    ],

                    // ── Sync Logs ──
                    _syncLogsSection(),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
    );
  }

  // ── Server name + status badge + IP ──
  Widget _header(Server s, Color stColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.name,
          style: GoogleFonts.inter(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.02),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.secondaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: stColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    s.status[0].toUpperCase() + s.status.substring(1),
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              s.ipAddress ?? s.hostname,
              style: GoogleFonts.inter(fontSize: 13, color: AppColors.secondary, letterSpacing: 0.5),
            ),
          ],
        ),
      ],
    );
  }

  // ── Metrics grid (storage, AI risk, stats) ──
  Widget _metricsGrid(Server s) {
    double? diskRatio;
    if (s.diskTotalBytes != null && s.diskUsedBytes != null && s.diskTotalBytes! > 0) {
      diskRatio = s.diskUsedBytes! / s.diskTotalBytes!;
    }

    return Column(
      children: [
        // Storage + AI Risk side-by-side
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Storage Card
            Expanded(child: _storageCard(s, diskRatio)),
            const SizedBox(width: 12),
            // AI Risk or Stats Card
            Expanded(child: s.riskScore != null ? _aiRiskCard(s) : _statsCard()),
          ],
        ),
      ],
    );
  }

  Widget _storageCard(Server s, double? diskRatio) {
    final pct = diskRatio != null ? (diskRatio * 100).toStringAsFixed(0) : '--';
    final used = s.diskUsedBytes != null ? '${(s.diskUsedBytes! / 1e9).toStringAsFixed(1)} GB' : '--';
    final total = s.diskTotalBytes != null ? '${(s.diskTotalBytes! / 1e9).toStringAsFixed(1)} GB' : '--';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
        boxShadow: ambientShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'STORAGE',
                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.08, color: AppColors.secondary),
              ),
              const Icon(Icons.storage_outlined, size: 18, color: AppColors.secondary),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '$pct%',
            style: GoogleFonts.inter(fontSize: 28, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text('$used / $total', style: GoogleFonts.inter(fontSize: 12, color: AppColors.secondary)),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: diskRatio ?? 0,
              minHeight: 8,
              backgroundColor: AppColors.surfaceVariant,
              valueColor: AlwaysStoppedAnimation<Color>(
                diskRatio != null && diskRatio > 0.85
                    ? AppColors.error
                    : diskRatio != null && diskRatio > 0.70
                        ? Colors.orange
                        : AppColors.primaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _aiRiskCard(Server s) {
    final score = s.riskScore!;
    final color = s.riskColor;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.1)),
        boxShadow: ambientShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AI RISK',
            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.08, color: AppColors.primary),
          ),
          const SizedBox(height: 8),
          Center(
            child: SizedBox(
              width: 72,
              height: 72,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: score / 100,
                    strokeWidth: 6,
                    backgroundColor: AppColors.outlineVariant.withValues(alpha: 0.3),
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                  Text(
                    '${score.toStringAsFixed(0)}%',
                    style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: color),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              s.riskLabel ?? 'Failure Risk',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 12, color: AppColors.secondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statsCard() {
    final successCount = _syncLogs.where((l) => l.status == 'success').length;
    final failCount = _syncLogs.where((l) => l.status != 'success').length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
        boxShadow: ambientShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'SYNC STATS',
            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.08, color: AppColors.secondary),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text('$successCount', style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.success)),
                    const SizedBox(height: 4),
                    Text('Success', style: GoogleFonts.inter(fontSize: 11, color: AppColors.secondary)),
                  ],
                ),
              ),
              Container(width: 1, height: 40, color: AppColors.outlineVariant.withValues(alpha: 0.4)),
              Expanded(
                child: Column(
                  children: [
                    Text('$failCount', style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w700, color: failCount > 0 ? AppColors.error : AppColors.onSurface)),
                    const SizedBox(height: 4),
                    Text('Failed', style: GoogleFonts.inter(fontSize: 11, color: AppColors.secondary)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── History chart ──
  Widget _historyChart() {
    final points = <FlSpot>[];
    for (var i = 0; i < _syncLogs.length && i < 14; i++) {
      final vol = _syncLogs[i].volumeCopiedBytes / 1e9;
      points.add(FlSpot(i.toDouble(), vol));
    }
    if (points.isEmpty) return const SizedBox.shrink();
    final maxY = points.map((e) => e.y).reduce((a, b) => a > b ? a : b);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
        boxShadow: ambientShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '14-Day Volume History',
                style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.3),
              ),
              Text(
                'GB',
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.secondary),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 140,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: (maxY * 1.2).ceilToDouble(),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (val) => FlLine(
                    color: AppColors.outlineVariant.withValues(alpha: 0.3),
                    strokeWidth: 1,
                  ),
                ),
                titlesData: const FlTitlesData(
                  show: true,
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 32)),
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: points.reversed.toList(),
                    isCurved: true,
                    color: AppColors.primaryContainer,
                    barWidth: 3,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.primaryContainer.withValues(alpha: 0.2),
                          AppColors.primaryContainer.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Sync logs section ──
  Widget _syncLogsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent Sync Operations',
              style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: -0.3),
            ),
            Text(
              'last 20',
              style: GoogleFonts.inter(color: AppColors.secondary, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_syncLogs.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
            ),
            child: Center(
              child: Text('No sync logs available.', style: GoogleFonts.inter(color: AppColors.secondary)),
            ),
          )
        else
          ..._syncLogs.take(20).toList().asMap().entries.map((entry) => _syncLogTile(entry.value, entry.key)),
      ],
    );
  }

  Widget _syncLogTile(SyncLog log, int index) {
    final isSuccess = log.status == 'success';
    final Color iconColor = isSuccess ? AppColors.success : AppColors.error;
    final formattedDate = log.startedAt.toLocal().toString().substring(0, 16);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 300 + (index * 60)),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - value)),
            child: child,
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: log.errorMessage != null
                ? () => showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Error Details'),
                        content: SingleChildScrollView(child: Text(log.errorMessage!)),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
                        ],
                      ),
                    )
                : null,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  // Icon container
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerLowest,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 4, offset: const Offset(0, 2)),
                      ],
                    ),
                    child: Icon(
                      isSuccess ? Icons.check_circle : Icons.warning_rounded,
                      color: iconColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${(log.volumeCopiedBytes / 1e9).toStringAsFixed(2)} GB transferred',
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Duration: ${log.durationSeconds}s · ${(log.bandwidthBps / 1e6).toStringAsFixed(1)} Mbps',
                          style: GoogleFonts.inter(fontSize: 12, color: AppColors.secondary),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formattedDate.substring(5),
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.secondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${log.durationSeconds}ms',
                        style: GoogleFonts.inter(fontSize: 11, color: AppColors.outline),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
