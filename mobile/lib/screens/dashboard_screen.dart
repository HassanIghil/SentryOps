import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/server.dart';
import '../providers/dashboard_provider.dart';
import '../providers/servers_provider.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeAnimation;
  bool _hasAnimated = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnimation =
        CurvedAnimation(parent: _animController, curve: Curves.easeInOut);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<DashboardProvider>().loadData();
      context.read<ServersProvider>().loadData();
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _maybeForwardAnimation(bool hasData) {
    if (!_hasAnimated && hasData) {
      _hasAnimated = true;
      _animController.forward(from: 0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<DashboardProvider>(
      builder: (context, dashboard, _) {
        return Consumer<ServersProvider>(
          builder: (context, servers, _) {
            final isLoading = (dashboard.isLoading &&
                    !dashboard.hasLoadedOnce) ||
                (servers.isLoading && !servers.hasLoadedOnce);
            final hasError = dashboard.error != null ||
                servers.error != null;
            final hasData =
                dashboard.hasLoadedOnce && servers.hasLoadedOnce;

            _maybeForwardAnimation(hasData);

            if (isLoading && !hasData) {
              return const Center(
                  child: CircularProgressIndicator());
            }

            if (hasError && !hasData) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline,
                          size: 56, color: AppColors.error),
                      const SizedBox(height: 16),
                      Text(
                        'Failed to sync dashboard',
                        style: GoogleFonts.inter(
                            fontWeight: FontWeight.w700,
                            fontSize: 18),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        dashboard.error ?? servers.error ??
                            'Unknown error',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                            color: AppColors.secondary),
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: () async {
                          if (!mounted) return;
                          await context
                              .read<DashboardProvider>()
                              .loadData(forceRefresh: true);
                          if (!mounted) return;
                          await context
                              .read<ServersProvider>()
                              .loadData(forceRefresh: true);
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final stats = dashboard.stats;
            final volumePoints = dashboard.volumePoints;
            final volumeCaption = dashboard.volumeCaption;
            final serverList = servers.servers;

            return RefreshIndicator(
              onRefresh: () async {
                await context
                    .read<DashboardProvider>()
                    .loadData(forceRefresh: true);
                await context
                    .read<ServersProvider>()
                    .loadData(forceRefresh: true);
              },
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    _summaryRow(stats),
                    const SizedBox(height: 28),
                    _sectionTitle('Supervised Servers',
                        trailing:
                            '${serverList.length} online'),
                    const SizedBox(height: 12),
                    ...serverList.map(_serverTile),
                    const SizedBox(height: 28),
                    _sectionTitle('Backup Volume History',
                        trailing: volumeCaption),
                    const SizedBox(height: 16),
                    _volumeChart(
                      volumePoints,
                      volumeCaption.split(', ').last,
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  int _asInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  double _asDouble(dynamic value, {double fallback = 0}) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? fallback;
  }

  Widget _sectionTitle(String title, {String? trailing}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3),
        ),
        if (trailing != null)
          Text(
            trailing,
            style: GoogleFonts.inter(
                color: AppColors.secondary,
                fontSize: 12,
                fontWeight: FontWeight.w600),
          ),
      ],
    );
  }

  Widget _summaryRow(Map<String, dynamic> stats) {
    final totals = (stats['totals'] as Map?) ?? {};
    final runs = _asInt(totals['total_runs']);
    final failed = _asInt(totals['failed_runs']);
    final volBytes = _asDouble(totals['volume_bytes']);

    return Row(
      children: [
        Expanded(
            child: _statCard('Sync Runs', '$runs', Icons.cached,
                AppColors.primary)),
        const SizedBox(width: 12),
        Expanded(
            child: _statCard(
                'Failed',
                '$failed',
                Icons.error_outline,
                failed > 0
                    ? AppColors.error
                    : AppColors.secondary)),
        const SizedBox(width: 12),
        Expanded(
            child: _statCard(
                'Copied',
                formatBytes(volBytes),
                Icons.storage_outlined,
                AppColors.tertiary)),
      ],
    );
  }

  Widget _statCard(
      String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color: AppColors.outline.withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(
            color: AppColors.outline.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
            spreadRadius: -3,
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: color),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: GoogleFonts.inter(
                color: AppColors.secondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.06),
          ),
        ],
      ),
    );
  }

  Widget _serverTile(Server s) {
    final Color stColor = s.isCritical
        ? AppColors.error
        : s.isWarning
            ? Colors.orange.shade700
            : AppColors.success;
    final formattedDate = s.lastSyncAt != null
        ? '${s.lastSyncAt!.toLocal().year}-${s.lastSyncAt!.toLocal().month.toString().padLeft(2, '0')}-${s.lastSyncAt!.toLocal().day.toString().padLeft(2, '0')} ${s.lastSyncAt!.toLocal().hour.toString().padLeft(2, '0')}:${s.lastSyncAt!.toLocal().minute.toString().padLeft(2, '0')}'
        : 'never';

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 400),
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
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color:
                  AppColors.outline.withValues(alpha: 0.35)),
          boxShadow: [
            BoxShadow(
              color: AppColors.outline.withValues(alpha: 0.12),
              blurRadius: 16,
              offset: const Offset(0, 4),
              spreadRadius: -2,
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => Navigator.pushNamed(
                context, '/server-detail',
                arguments: s),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: stColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.dns_outlined,
                        color: stColor, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.name,
                          style: GoogleFonts.inter(
                              fontWeight: FontWeight.w600,
                              fontSize: 15),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Host: ${s.hostname}',
                          style: GoogleFonts.inter(
                              color: AppColors.secondary,
                              fontSize: 12),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Last Sync: $formattedDate - ${s.syncRunsCount} runs, ${s.failedRunsCount} failed',
                          style: GoogleFonts.inter(
                              color: AppColors.outline,
                              fontSize: 11),
                        ),
                        if (s.riskScore != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(Icons.insights,
                                  size: 14,
                                  color: s.riskColor),
                              const SizedBox(width: 4),
                              Text(
                                'Risk ${s.riskScore!.toStringAsFixed(0)}%',
                                style: GoogleFonts.inter(
                                    color: s.riskColor,
                                    fontSize: 12,
                                    fontWeight:
                                        FontWeight.w600),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding:
                            const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: stColor,
                          borderRadius:
                              BorderRadius.circular(10),
                        ),
                        child: Text(
                          s.status.toUpperCase(),
                          style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.06),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (s.diskTotalBytes != null &&
                          s.diskUsedBytes != null)
                        Text(
                          '${formatBytes(s.diskUsedBytes!)}/${formatBytes(s.diskTotalBytes!)}\n${formatBytes(s.copiedBytes)} copied',
                          style: GoogleFonts.inter(
                              color: AppColors.outline,
                              fontSize: 11,
                              fontWeight: FontWeight.w500),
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

  Widget _volumeChart(List<FlSpot> volumePoints, String unit) {
    if (volumePoints.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
              color:
                  AppColors.outline.withValues(alpha: 0.2)),
        ),
        child: Center(
          child: Text('No volume data yet.',
              style:
                  GoogleFonts.inter(color: AppColors.secondary)),
        ),
      );
    }
    final maxY = volumePoints.map((e) => e.y).fold(0.0, max);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 20, 20, 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color:
                AppColors.outline.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryContainer
                .withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
            spreadRadius: -2,
          ),
        ],
      ),
      child: SizedBox(
        height: 220,
        child: LineChart(
          LineChartData(
            minY: 0,
            maxY: (maxY * 1.25).ceilToDouble(),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (val) => FlLine(
                color: AppColors.outlineVariant
                    .withValues(alpha: 0.4),
                strokeWidth: 1,
              ),
            ),
            titlesData: FlTitlesData(
              show: true,
              rightTitles: const AxisTitles(
                  sideTitles:
                      SideTitles(showTitles: false)),
              topTitles: const AxisTitles(
                  sideTitles:
                      SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (val, meta) {
                    return Padding(
                      padding:
                          const EdgeInsets.only(top: 8.0),
                      child: Text(
                        'D${val.toInt() + 1}',
                        style: GoogleFonts.inter(
                            color: AppColors.outline,
                            fontSize: 10),
                      ),
                    );
                  },
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 32,
                  getTitlesWidget: (val, meta) {
                    return Text(
                      '${val.toInt()}$unit',
                      style: GoogleFonts.inter(
                          color: AppColors.outline,
                          fontSize: 10),
                    );
                  },
                ),
              ),
            ),
            borderData: FlBorderData(show: false),
            lineBarsData: [
              LineChartBarData(
                spots: volumePoints,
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
                      AppColors.primaryContainer
                          .withValues(alpha: 0.2),
                      AppColors.primaryContainer
                          .withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
