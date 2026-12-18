import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/server.dart';
import '../models/sync_log.dart';
import '../providers/server_logs_provider.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

class ServerDetailScreen extends StatefulWidget {
  const ServerDetailScreen({super.key, required this.server});
  final Server server;

  @override
  State<ServerDetailScreen> createState() => _ServerDetailScreenState();
}

class _ServerDetailScreenState extends State<ServerDetailScreen>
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
        CurvedAnimation(parent: _animController, curve: Curves.easeIn);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context
          .read<ServerLogsProvider>()
          .loadData(widget.server.id);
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
    final s = widget.server;
    final Color stColor = s.isCritical
        ? AppColors.error
        : s.isWarning
            ? Colors.orange.shade700
            : AppColors.success;
    final serverId = s.id;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).serverDetails),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Consumer<ServerLogsProvider>(
        builder: (context, provider, _) {
          final isLoading =
              provider.isLoadingFor(serverId) &&
              !provider.hasLoadedOnceFor(serverId);
          final syncLogs = provider.logsFor(serverId);
          final error = provider.errorFor(serverId);

          _maybeForwardAnimation(
              !isLoading && provider.hasLoadedOnceFor(serverId));

          if (isLoading) {
            return const Center(
                child: CircularProgressIndicator());
          }

          return RefreshIndicator(
            onRefresh: () => provider.loadData(serverId,
                forceRefresh: true),
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  _header(s, stColor),
                  const SizedBox(height: 24),
                  _metricsGrid(s, syncLogs),
                  const SizedBox(height: 24),
                  if (error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.errorContainer
                            .withValues(alpha: 0.3),
                        border: Border.all(
                            color: AppColors.error
                                .withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline,
                              color: AppColors.error,
                              size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Could not load sync logs',
                                  style: GoogleFonts.inter(
                                      fontWeight:
                                          FontWeight.w600,
                                      fontSize: 14,
                                      color:
                                          AppColors.error),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  error,
                                  style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: AppColors
                                          .secondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  if (syncLogs.isNotEmpty) ...[
                    _historyChart(syncLogs),
                    const SizedBox(height: 24),
                  ],
                  _syncLogsSection(syncLogs),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _header(Server s, Color stColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.name,
          style: GoogleFonts.inter(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.02),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 10, vertical: 4),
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
                    s.status[0].toUpperCase() +
                        s.status.substring(1),
                    style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              s.ipAddress ?? s.hostname,
              style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.secondary,
                  letterSpacing: 0.5),
            ),
          ],
        ),
      ],
    );
  }

  Widget _metricsGrid(Server s, List<SyncLog> syncLogs) {
    double? diskRatio;
    if (s.diskTotalBytes != null &&
        s.diskUsedBytes != null &&
        s.diskTotalBytes! > 0) {
      diskRatio = s.diskUsedBytes! / s.diskTotalBytes!;
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _storageCard(s, diskRatio)),
          const SizedBox(width: 12),
          Expanded(
            child: s.riskScore != null
                ? _aiRiskCard(s)
                : _statsCard(syncLogs),
          ),
        ],
      ),
    );
  }

  Widget _storageCard(Server s, double? diskRatio) {
    final pct =
        diskRatio != null ? (diskRatio * 100).toStringAsFixed(0) : '--';
    final used = s.diskUsedBytes != null
        ? formatBytes(s.diskUsedBytes!)
        : '--';
    final total = s.diskTotalBytes != null
        ? formatBytes(s.diskTotalBytes!)
        : '--';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color: AppColors.outline.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: AppColors.outline.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 3),
            spreadRadius: -1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppLocalizations.of(context).storage,
                style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.08,
                    color: AppColors.secondary),
              ),
              const Icon(Icons.storage_outlined,
                  size: 18, color: AppColors.secondary),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '$pct%',
            style: GoogleFonts.inter(
                fontSize: 32, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text('$used / $total',
              style: GoogleFonts.inter(
                  fontSize: 12, color: AppColors.secondary)),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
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
    final textColor = score >= 70
        ? AppColors.error
        : score >= 40
            ? Colors.orange.shade800
            : AppColors.success;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: AppColors.outline.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 3),
            spreadRadius: -1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppLocalizations.of(context).aiRisk,
                style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.08,
                    color: AppColors.secondary),
              ),
              const Icon(Icons.psychology_outlined,
                  size: 18, color: AppColors.secondary),
            ],
          ),
          const SizedBox(height: 8),
          Center(
            child: SizedBox(
              width: 75,
              height: 75,
              child: Stack(
                fit: StackFit.expand,
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: score / 100,
                    strokeWidth: 8,
                    strokeCap: StrokeCap.round,
                    backgroundColor:
                        AppColors.outlineVariant.withValues(alpha: 0.3),
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(22),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${score.toStringAsFixed(0)}%',
                        style: GoogleFonts.inter(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: textColor),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              s.riskLabel ?? 'Failure Risk',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.secondary,
                  fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statsCard(List<SyncLog> syncLogs) {
    final successCount =
        syncLogs.where((l) => l.status == 'success').length;
    final failCount =
        syncLogs.where((l) => l.status != 'success').length;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color: AppColors.outline.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: AppColors.outline.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 3),
            spreadRadius: -1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context).syncStats,
            style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.08,
                color: AppColors.secondary),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text('$successCount',
                        style: GoogleFonts.inter(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: AppColors.success)),
                    const SizedBox(height: 4),
                    Text(AppLocalizations.of(context).success,
                        style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.secondary,
                            fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
              Container(
                  width: 1,
                  height: 40,
                  color: AppColors.outlineVariant
                      .withValues(alpha: 0.2)),
              Expanded(
                child: Column(
                  children: [
                    Text('$failCount',
                        style: GoogleFonts.inter(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: failCount > 0
                                ? AppColors.error
                                : AppColors.onSurface)),
                    const SizedBox(height: 4),
                    Text(AppLocalizations.of(context).failed,
                        style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.secondary,
                            fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _historyChart(List<SyncLog> syncLogs) {
    // syncLogs are newest-first; plot the newest 14 oldest->newest so the
    // x-axis runs -13d (left) .. Today (right).
    final chronological = syncLogs.take(14).toList().reversed.toList();
    final rawVolumes = chronological
        .map((e) => e.volumeCopiedBytes.toDouble())
        .toList();
    final maxVol = rawVolumes.fold<double>(0, (a, b) => a > b ? a : b);
    final (divisor, unit) = pickBytesUnit(maxVol);
    final points = rawVolumes
        .asMap()
        .entries
        .map((e) => FlSpot(e.key.toDouble(), e.value / divisor))
        .toList();
    if (points.isEmpty) return const SizedBox.shrink();
    final maxY = points.map((e) => e.y).reduce((a, b) => a > b ? a : b);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color: AppColors.outline.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: AppColors.outline.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 3),
            spreadRadius: -1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '14-Day Volume History',
                style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.3),
              ),
              Text(
                unit,
                style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Volume copied',
                style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.secondary,
                    fontWeight: FontWeight.w500),
              ),
            ],
          ),
          const SizedBox(height: 12),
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
                    color: AppColors.outlineVariant
                        .withValues(alpha: 0.3),
                    strokeWidth: 1,
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (spots) => spots
                        .map(
                          (spot) => LineTooltipItem(
                            '${spot.y.toStringAsFixed(1)} $unit',
                            const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        )
                        .toList(),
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
                      reservedSize: 24,
                      interval: 2,
                      getTitlesWidget: (value, meta) {
                        final day = value.toInt();
                        final fromToday = points.length - 1 - day;
                        if (fromToday < 0) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            fromToday == 0 ? 'Today' : '-${fromToday}d',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.secondary,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 36,
                      getTitlesWidget: (value, meta) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Text(
                          value.toInt().toString(),
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.secondary,
                          ),
                        ),
                      ),
                    ),
                  ),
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
        ],
      ),
    );
  }

  Widget _syncLogsSection(List<SyncLog> syncLogs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              AppLocalizations.of(context).recentSyncOps,
              style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.3),
            ),
            Text(
              'last 20',
              style: GoogleFonts.inter(
                  color: AppColors.secondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (syncLogs.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: Colors.black.withValues(alpha: 0.05)),
            ),
            child: Center(
              child: Text(AppLocalizations.of(context).noSyncLogs,
                  style: GoogleFonts.inter(
                      color: AppColors.secondary)),
            ),
          )
        else
          ...syncLogs
              .take(20)
              .toList()
              .asMap()
              .entries
              .map((entry) =>
                  _syncLogTile(entry.value, entry.key)),
      ],
    );
  }

  Widget _syncLogTile(SyncLog log, int index) {
    final isSuccess = log.status == 'success';
    final Color iconColor =
        isSuccess ? AppColors.success : AppColors.error;
    final formattedDate =
        log.startedAt.toLocal().toString().substring(0, 16);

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
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: AppColors.outline.withValues(alpha: 0.25)),
          boxShadow: [
            BoxShadow(
              color: iconColor.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 2),
              spreadRadius: -1,
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: log.errorMessage != null
                ? () => showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title:
                            Text(AppLocalizations.of(ctx).errorDetails),
                        content: SingleChildScrollView(
                            child:
                                Text(log.errorMessage!)),
                        actions: [
                          TextButton(
                              onPressed: () =>
                                  Navigator.pop(ctx),
                              child:
                                  Text(AppLocalizations.of(ctx).close)),
                        ],
                      ),
                    )
                : null,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: iconColor
                          .withValues(alpha: 0.1),
                      borderRadius:
                          BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isSuccess
                          ? Icons.check_circle
                          : Icons.warning_rounded,
                      color: iconColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${formatBytes(log.volumeCopiedBytes)} transferred',
                          style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight:
                                  FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Duration: ${log.durationSeconds}s - ${(log.bandwidthBps / 1e6).toStringAsFixed(1)} Mbps',
                          style: GoogleFonts.inter(
                              fontSize: 12,
                              color:
                                  AppColors.secondary),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.end,
                    children: [
                      Text(
                        formattedDate.substring(5),
                        style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.secondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${log.durationSeconds}s',
                        style: GoogleFonts.inter(
                            fontSize: 11,
                            color: AppColors.outline),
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
