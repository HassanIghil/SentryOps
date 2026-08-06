import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../l10n/generated/app_localizations.dart';
import '../providers/thresholds_provider.dart';
import '../theme/app_theme.dart';

class ThresholdsScreen extends StatefulWidget {
  const ThresholdsScreen({super.key});
  @override
  State<ThresholdsScreen> createState() => _ThresholdsScreenState();
}

class _ThresholdsScreenState extends State<ThresholdsScreen>
    with TickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeAnimation;
  AnimationController? _skeletonController;
  Animation<double>? _skeletonPulse;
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
      context.read<ThresholdsProvider>().loadData();
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    _skeletonController?.dispose();
    super.dispose();
  }

  /// Starts the skeleton pulse the first time the loading state is shown.
  /// Kept out of [initState] because starting a ticker there is unsafe.
  void _ensureSkeletonRunning() {
    if (_reducedMotion) return;
    if (_skeletonController?.isAnimating ?? false) return;
    final controller = _skeletonController ??=
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 900),
        );
    _skeletonPulse ??= Tween<double>(begin: 0.45, end: 1.0).animate(
      CurvedAnimation(parent: controller, curve: Curves.easeInOut),
    );
    controller.repeat(reverse: true);
  }

  void _maybeForwardAnimation(bool isLoading, ThresholdsProvider provider) {
    if (!_hasAnimated && !isLoading && provider.hasLoadedOnce) {
      _hasAnimated = true;
      _animController.forward(from: 0.0);
    }
  }

  bool get _reducedMotion =>
      MediaQuery.disableAnimationsOf(context);

  Future<void> _deleteThreshold(int id) async {
    final l10n = AppLocalizations.of(context);
    final provider = context.read<ThresholdsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteRuleQ),
        content: Text(l10n.deleteRuleConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
            ),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await provider.deleteThreshold(id);
      } catch (e) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.deleteFailed)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.canPop ?? false;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: canPop
          ? AppBar(
              title: Text(AppLocalizations.of(context).alertThresholds),
              automaticallyImplyLeading: true,
            )
          : null,
      body: Consumer<ThresholdsProvider>(
        builder: (context, provider, _) {
          final isLoading = provider.isLoading && !provider.hasLoadedOnce;
          final hasError = provider.error != null && !provider.hasLoadedOnce;
          final thresholds = provider.thresholds;

          _maybeForwardAnimation(isLoading, provider);

          if (isLoading) {
            return _buildSkeleton(context);
          }

          if (hasError) {
            return _buildError(context, provider);
          }

          return RefreshIndicator(
            onRefresh: () => provider.loadData(forceRefresh: true),
            child: thresholds.isEmpty
                ? _buildEmpty(context)
                : FadeTransition(
                    opacity: _fadeAnimation,
                    child: _buildList(context, provider, thresholds),
                  ),
          );
        },
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Loading skeleton
  // -------------------------------------------------------------------------
  Widget _buildSkeleton(BuildContext context) {
    _ensureSkeletonRunning();
    Widget skeletonCard() => Container(
          height: 128,
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: AppColors.outline.withValues(alpha: 0.35)),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 140,
                          height: 14,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: 96,
                          height: 10,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                height: 14,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(7),
                ),
              ),
            ],
          ),
        );

    final cards = List.generate(
      3,
      (_) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: skeletonCard(),
      ),
    );

    if (_reducedMotion) {
      return ListView(
        padding: const EdgeInsets.all(24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: cards,
      );
    }

    return FadeTransition(
      opacity: _skeletonPulse!,
      child: ListView(
        padding: const EdgeInsets.all(24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: cards,
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Error state
  // -------------------------------------------------------------------------
  Widget _buildError(BuildContext context, ThresholdsProvider provider) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.errorContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.error_outline,
                  size: 34, color: AppColors.error),
            ),
            const SizedBox(height: 20),
            Text(
              l10n.failedToSync,
              style: GoogleFonts.inter(
                  fontWeight: FontWeight.w700, fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text(
              provider.error ?? l10n.unknownError,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: AppColors.secondary),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => provider.loadData(forceRefresh: true),
              icon: const Icon(Icons.refresh),
              label: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Empty state
  // -------------------------------------------------------------------------
  Widget _buildEmpty(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: SizedBox(
        height: MediaQuery.of(context).size.height,
        child: Center(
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
                    border: Border.all(
                        color: AppColors.outline.withValues(alpha: 0.3)),
                  ),
                  child: Icon(
                    Icons.notifications_off_outlined,
                    size: 40,
                    color: AppColors.secondary,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  l10n.noRules,
                  style: GoogleFonts.inter(
                      fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.noRulesSubtitle,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                      color: AppColors.secondary, fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () =>
                      Navigator.pushNamed(context, '/thresholds/new'),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.addRule),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Stats row + grouped list
  // -------------------------------------------------------------------------
  Widget _buildList(BuildContext context, ThresholdsProvider provider,
      List<Map<String, dynamic>> thresholds) {
    final l10n = AppLocalizations.of(context);
    final active = thresholds.where((t) => t['is_active'] as bool? ?? true).toList();
    final paused = thresholds
        .where((t) => !(t['is_active'] as bool? ?? true))
        .toList();
    final aiCount = thresholds.where((t) => t['ai_recommended'] as bool? ?? false).length;

    return ListView(
      padding: const EdgeInsets.all(24),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        Row(
          children: [
            Expanded(
                child: _statCard(l10n.rulesLabel, '${thresholds.length}',
                    Icons.rule, AppColors.primary)),
            const SizedBox(width: 12),
            Expanded(
                child: _statCard(l10n.active, '${active.length}',
                    Icons.check_circle_outline, AppColors.success)),
            const SizedBox(width: 12),
            Expanded(
                child: _statCard(l10n.aiRules, '$aiCount',
                    Icons.auto_awesome, AppColors.ai)),
          ],
        ),
        const SizedBox(height: 28),
        _sectionTitle(l10n.alertThresholds),
        const SizedBox(height: 8),
        if (active.isNotEmpty) ...[
          const SizedBox(height: 8),
          _groupHeader(l10n.active, active.length, AppColors.success),
          const SizedBox(height: 10),
          ..._ruleTiles(active, 0),
        ],
        if (paused.isNotEmpty) ...[
          const SizedBox(height: 20),
          _groupHeader(l10n.paused, paused.length, AppColors.outline),
          const SizedBox(height: 10),
          ..._ruleTiles(paused, active.length),
        ],
        const SizedBox(height: 20),
      ],
    );
  }

  List<Widget> _ruleTiles(List<Map<String, dynamic>> tiles, int startIndex) {
    return [
      for (var i = 0; i < tiles.length; i++)
        _ruleCard(tiles[i], startIndex + i),
    ];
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

  Widget _groupHeader(String label, int count, Color color) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label.toUpperCase(),
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.12,
            color: AppColors.secondary,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '$count',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.outline.withValues(alpha: 0.45)),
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
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.06),
          ),
        ],
      ),
    );
  }

  Widget _ruleCard(Map<String, dynamic> t, int index) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final int? serverId = t['server_id'] as int?;
    final String metric = t['metric'] ?? 'volume_bytes';
    final String op = t['operator'] ?? 'lt';
    final num value = num.tryParse(t['value'].toString()) ?? 0;
    final bool active = t['is_active'] as bool? ?? true;
    final bool isAi = t['ai_recommended'] as bool? ?? false;

    String metricLabel = metric;
    String unit = '';
    if (metric == 'volume_bytes') {
      metricLabel = l10n.backupVolume;
      unit = 'GB';
    } else if (metric == 'duration_seconds') {
      metricLabel = l10n.syncDuration;
      unit = 'sec';
    } else if (metric == 'disk_free_percent') {
      metricLabel = l10n.diskFree;
      unit = '%';
    }

    String opLabel = op;
    switch (op) {
      case 'lt':
        opLabel = l10n.opLessThan;
        break;
      case 'gt':
        opLabel = l10n.opGreaterThan;
        break;
      case 'lte':
        opLabel = l10n.opLessOrEqual;
        break;
      case 'gte':
        opLabel = l10n.opGreaterOrEqual;
        break;
      case 'eq':
        opLabel = l10n.opEqual;
        break;
    }

    double displayVal = value.toDouble();
    String sizeUnit = unit;
    if (metric == 'volume_bytes') {
      if (displayVal >= 1024 * 1024 * 1024 * 1024) {
        displayVal = displayVal / (1024 * 1024 * 1024 * 1024);
        sizeUnit = 'TB';
      } else if (displayVal >= 1024 * 1024 * 1024) {
        displayVal = displayVal / (1024 * 1024 * 1024);
        sizeUnit = 'GB';
      } else if (displayVal >= 1024 * 1024) {
        displayVal = displayVal / (1024 * 1024);
        sizeUnit = 'MB';
      } else if (displayVal >= 1024) {
        displayVal = displayVal / 1024;
        sizeUnit = 'KB';
      } else {
        sizeUnit = 'B';
      }
    }

    final accentColor = active
        ? (isAi ? AppColors.ai : theme.colorScheme.primary)
        : AppColors.outline;
    final icon = isAi
        ? Icons.auto_awesome
        : _metricIcon(metric);

    Widget card = Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: active
                ? AppColors.outline.withValues(alpha: 0.35)
                : AppColors.outline.withValues(alpha: 0.2)),
        boxShadow: active
            ? [
                BoxShadow(
                  color: AppColors.outline.withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                  spreadRadius: -2,
                ),
              ]
            : null,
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
              await context
                  .read<ThresholdsProvider>()
                  .loadData(forceRefresh: true);
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: accentColor, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  metricLabel,
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: active
                                        ? AppColors.onSurface
                                        : AppColors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              if (isAi) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.aiContainer,
                                    borderRadius:
                                        BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'AI',
                                    style: GoogleFonts.inter(
                                      color: AppColors.aiOnContainer,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            serverId != null
                                ? l10n.serverIdLabel('$serverId')
                                : l10n.globalRule,
                            style: GoogleFonts.inter(
                              color: active
                                  ? AppColors.secondary
                                  : AppColors.outline,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          color: AppColors.error, size: 20),
                      tooltip: l10n.deleteRule,
                      onPressed: () => _deleteThreshold(t['id']),
                      padding: const EdgeInsets.all(8),
                      constraints: const BoxConstraints(
                          minWidth: 40, minHeight: 40),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: accentColor.withValues(alpha: 0.15)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        active
                            ? Icons.notifications_active_outlined
                            : Icons.notifications_off_outlined,
                        size: 16,
                        color: accentColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.alertIfLine(
                              metricLabel,
                              opLabel,
                              displayVal.toStringAsFixed(1),
                              sizeUnit),
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            height: 1.4,
                            color: active
                                ? AppColors.onSurfaceVariant
                                : AppColors.outline,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.success.withValues(alpha: 0.12)
                        : AppColors.outline.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    active ? l10n.active : l10n.paused,
                    style: GoogleFonts.inter(
                      color: active ? AppColors.success : AppColors.outline,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (_reducedMotion) {
      return Padding(padding: const EdgeInsets.only(bottom: 12), child: card);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TweenAnimationBuilder<double>(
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
        child: card,
      ),
    );
  }

  IconData _metricIcon(String metric) {
    switch (metric) {
      case 'duration_seconds':
        return Icons.timer_outlined;
      case 'disk_free_percent':
        return Icons.sd_storage_outlined;
      case 'volume_bytes':
        return Icons.storage_outlined;
      default:
        return Icons.notifications_active_outlined;
    }
  }
}