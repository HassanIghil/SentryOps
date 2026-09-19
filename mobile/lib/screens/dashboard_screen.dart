import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../l10n/generated/app_localizations.dart';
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
                        AppLocalizations.of(context).failedToSync,
                        style: GoogleFonts.inter(
                            fontWeight: FontWeight.w700,
                            fontSize: 18),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        dashboard.error ?? servers.error ??
                            AppLocalizations.of(context).unknownError,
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
                        label: Text(AppLocalizations.of(context).retry),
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
                    _sectionTitle(
                        AppLocalizations.of(context).supervisedServers,
                        trailing:
                            AppLocalizations.of(context).onlineCount(
                                '${serverList.length}')),
                    const SizedBox(height: 12),
                    ...serverList.map(_serverTile),
                    const SizedBox(height: 28),
                    _sectionTitle(
                        AppLocalizations.of(context).backupVolumeHistory,
                        trailing: volumeCaption),
                    const SizedBox(height: 16),
                    _volumeChart(
                      volumePoints,
                      dashboard.volumeDayLabels,
                      dashboard.volumeTooltipLabels,
                      dashboard.volumeFailedCounts,
                      volumeCaption.split(', ').last,
                      dashboard.volumeAverage,
                      dashboard.volumeTrendDelta,
                      dashboard.volumePeak,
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
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3),
          ),
        ),
        if (trailing != null)
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 3),
            child: Text(
              trailing,
              style: GoogleFonts.inter(
                  color: AppColors.secondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }

  Widget _summaryRow(Map<String, dynamic> stats) {
    final l10n = AppLocalizations.of(context);
    final totals = (stats['totals'] as Map?) ?? {};
    final runs = _asInt(totals['total_runs']);
    final failed = _asInt(totals['failed_runs']);
    final volBytes = _asDouble(totals['volume_bytes']);

    return Row(
      children: [
        Expanded(
            child: _statCard(l10n.syncRuns, '$runs', Icons.cached,
                AppColors.primary)),
        const SizedBox(width: 12),
        Expanded(
            child: _statCard(
                l10n.failed,
                '$failed',
                Icons.error_outline,
                failed > 0
                    ? AppColors.error
                    : AppColors.secondary)),
        const SizedBox(width: 12),
        Expanded(
            child: _statCard(
                l10n.copied,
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
    final l10n = AppLocalizations.of(context);
    final Color stColor = s.isCritical
        ? AppColors.error
        : s.isWarning
            ? Colors.orange.shade700
            : AppColors.success;
    final formattedDate = s.lastSyncAt != null
        ? '${s.lastSyncAt!.toLocal().year}-${s.lastSyncAt!.toLocal().month.toString().padLeft(2, '0')}-${s.lastSyncAt!.toLocal().day.toString().padLeft(2, '0')} ${s.lastSyncAt!.toLocal().hour.toString().padLeft(2, '0')}:${s.lastSyncAt!.toLocal().minute.toString().padLeft(2, '0')}'
        : l10n.never;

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
                          l10n.hostColon(s.hostname),
                          style: GoogleFonts.inter(
                              color: AppColors.secondary,
                              fontSize: 12),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.lastSyncLine(formattedDate,
                              '${s.syncRunsCount}', '${s.failedRunsCount}'),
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
                                l10n.riskScore(
                                    s.riskScore!.toStringAsFixed(0)),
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

  Widget _volumeChart(
    List<FlSpot> volumePoints,
    List<String> dayLabels,
    List<String> tooltipLabels,
    List<int> failedCounts,
    String unit,
    double average,
    double trendDelta,
    double peak) {
  if (volumePoints.isEmpty) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.outline.withValues(alpha: 0.2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.history_toggle_off,
              size: 40, color: AppColors.outline.withValues(alpha: 0.6)),
          const SizedBox(height: 12),
          Text(l10n.noVolumeData,
              style: GoogleFonts.inter(color: AppColors.secondary)),
          const SizedBox(height: 4),
          Text(l10n.syncRunsRecord,
              style: GoogleFonts.inter(
                  color: AppColors.outline, fontSize: 12)),
        ],
      ),
    );
  }

  final maxY = volumePoints.map((e) => e.y).fold(0.0, max);
  final peakIndex = volumePoints
      .map((e) => e.y)
      .toList()
      .indexWhere((y) => y >= peak);
  final hasFailures = failedCounts.any((c) => c > 0);

  return Container(
    padding: const EdgeInsets.fromLTRB(12, 20, 20, 16),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: AppColors.outline.withValues(alpha: 0.2)),
      boxShadow: [
        BoxShadow(
          color: AppColors.primaryContainer.withValues(alpha: 0.08),
          blurRadius: 16,
          offset: const Offset(0, 4),
          spreadRadius: -2,
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _chartHeader(context, unit, trendDelta),
        const SizedBox(height: 12),
        SizedBox(
          height: 220,
          child: LineChart(
            LineChartData(
              minY: 0,
              maxY: (maxY * 1.25).ceilToDouble() <= 0
                  ? 1
                  : (maxY * 1.25).ceilToDouble(),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (val) => FlLine(
                  color:
                      AppColors.outlineVariant.withValues(alpha: 0.4),
                  strokeWidth: 1,
                ),
              ),
              titlesData: FlTitlesData(
                show: true,
                rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    reservedSize: 32,
                    getTitlesWidget: (val, meta) {
                      final i = val.toInt();
                      if (val != i || i < 0 || i >= dayLabels.length) {
                        return const SizedBox.shrink();
                      }
                      // Keep both endpoints and evenly spaced dates between
                      // them, without removing any of the tappable points.
                      final labelCount = min(dayLabels.length,
                          meta.parentAxisSize < 480
                              ? 4
                              : max(4, (meta.parentAxisSize / 72).floor()));
                      final visibleIndices = {
                        for (var tick = 0; tick < labelCount; tick++)
                          labelCount == 1
                              ? 0
                              : (tick * (dayLabels.length - 1) /
                                      (labelCount - 1)).round(),
                      };
                      if (!visibleIndices.contains(i)) {
                        return const SizedBox.shrink();
                      }
                      return SideTitleWidget(
                        axisSide: meta.axisSide,
                        fitInside: SideTitleFitInsideData.fromTitleMeta(meta,
                            distanceFromEdge: 0),
                        child: Text(
                          dayLabels[i],
                          maxLines: 1,
                          style: GoogleFonts.inter(
                              color: AppColors.secondary, fontSize: 10),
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
                      if (val.toInt() == 0) {
                        return const SizedBox.shrink();
                      }
                      return Text(
                        '${val.toInt()}$unit',
                        style: GoogleFonts.inter(
                            color: AppColors.outline, fontSize: 10),
                      );
                    },
                  ),
                ),
              ),
              extraLinesData: ExtraLinesData(
                horizontalLines: [
                  if (average > 0)
                    HorizontalLine(
                      y: average,
                      color: AppColors.tertiary.withValues(alpha: 0.8),
                      strokeWidth: 1.4,
                      dashArray: [6, 5],
                    ),
                ],
              ),
              borderData: FlBorderData(show: false),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipColor: (_) => AppColors.inverseSurface,
                  getTooltipItems: (touchedSpots) {
                    return touchedSpots.map((spot) {
                      final i = spot.x.toInt();
                      final label =
                          (i >= 0 && i < tooltipLabels.length)
                              ? tooltipLabels[i]
                              : AppLocalizations.of(context).dayX('${i + 1}');
                      final failed =
                          (i >= 0 && i < failedCounts.length)
                              ? failedCounts[i]
                              : 0;
                      final valueText =
                          '${_trim(spot.y)} $unit';
                      return LineTooltipItem(
                        failed > 0
                            ? '$label\n$valueText\n${AppLocalizations.of(context).failedRuns(failed)}'
                            : '$label\n$valueText',
                        GoogleFonts.inter(
                          color: AppColors.inverseOnSurface,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      );
                    }).toList();
                  },
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: volumePoints,
                  isCurved: true,
                  color: AppColors.primaryContainer,
                  barWidth: 3,
                  dotData: FlDotData(
                    show: true,
                    getDotPainter: (spot, percent, barData, index) {
                      final failed =
                          (index >= 0 && index < failedCounts.length)
                              ? failedCounts[index] > 0
                              : false;
                      if (failed) {
                        return FlDotCirclePainter(
                          radius: 5,
                          color: AppColors.error,
                          strokeColor: AppColors.onError,
                          strokeWidth: 2,
                        );
                      }
                      if (index == peakIndex) {
                        return FlDotCirclePainter(
                          radius: 4.5,
                          color: AppColors.primary,
                          strokeColor: AppColors.onPrimary,
                          strokeWidth: 2,
                        );
                      }
                      return FlDotCirclePainter(
                        radius: 3,
                        color: AppColors.primaryContainer,
                        strokeColor:
                            AppColors.primaryFixedDim.withValues(alpha: 0.6),
                        strokeWidth: 1,
                      );
                    },
                  ),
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
        const SizedBox(height: 12),
        _chartFooter(context, unit, average, peak, hasFailures),
      ],
    ),
  );
}

String _trim(double value) {
  final r = value.roundToDouble();
  return value == r
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);
}

Widget _chartHeader(BuildContext context, String unit, double trendDelta) {
  final l10n = AppLocalizations.of(context);
  final positive = trendDelta >= 0;
  final trendColor =
      positive ? AppColors.tertiary : AppColors.error;
  final trendIcon = positive ? Icons.trending_up : Icons.trending_down;
  return Row(
    children: [
      Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: AppColors.primaryContainer.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.storage_rounded,
            color: AppColors.primary, size: 17),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.backupThroughput,
                style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurface)),
            Text(l10n.tapAnyPoint,
                style: GoogleFonts.inter(
                    color: AppColors.outline, fontSize: 11)),
          ],
        ),
      ),
      Row(
        children: [
          Icon(trendIcon, size: 16, color: trendColor),
          const SizedBox(width: 3),
          Text(
            '${positive ? '+' : '-'}${trendDelta.abs().toStringAsFixed(1)}%',
            style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: trendColor),
          ),
          const SizedBox(width: 3),
          Text(l10n.vsStart,
              style: GoogleFonts.inter(
                  color: AppColors.outline, fontSize: 11)),
        ],
      ),
    ],
  );
}

Widget _chartFooter(BuildContext context, String unit, double average, double peak, bool hasFailures) {
  final l10n = AppLocalizations.of(context);
  return LayoutBuilder(builder: (context, constraints) {
    final compact = constraints.maxWidth < 360;
    final chips = <Widget>[
      if (average > 0)
        _chartChip(
          Icons.horizontal_rule,
          l10n.avgLabel(_trim(average), unit),
          AppColors.tertiary,
          compact: compact,
        ),
      _chartChip(
        Icons.keyboard_double_arrow_up,
        l10n.peakLabel(_trim(peak), unit),
        AppColors.primary,
        compact: compact,
      ),
      if (hasFailures)
        _chartChip(
          Icons.error_outline,
          l10n.failedDays,
          AppColors.error,
          compact: compact,
        ),
    ];
    return Row(
      children: [
        for (var i = 0; i < chips.length; i++) ...[
          if (i > 0) SizedBox(width: compact ? 4 : 8),
          Flexible(child: chips[i]),
        ],
      ],
    );
  });
}

Widget _chartChip(IconData icon, String label, Color color, {bool compact = false}) {
  return Container(
    padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.25)),
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 12 : 14, color: color),
          SizedBox(width: compact ? 3 : 5),
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: GoogleFonts.inter(
                fontSize: compact ? 10 : 11,
                fontWeight: FontWeight.w600,
                color: color),
          ),
        ],
      ),
    ),
  );
}
}
