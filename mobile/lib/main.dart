import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'models/alert_threshold.dart';
import 'models/server.dart';
import 'providers/dashboard_provider.dart';
import 'providers/insights_provider.dart';
import 'providers/server_logs_provider.dart';
import 'providers/servers_provider.dart';
import 'providers/thresholds_provider.dart';
import 'screens/dashboard_screen.dart';
import 'screens/login_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/server_detail_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/threshold_form_screen.dart';
import 'screens/thresholds_screen.dart';
import 'services/api_service.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.init();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()),
        Provider<ApiService>(create: (_) => ApiService()),
        // Per-domain data providers. Created once here so their state
        // survives across screen navigations (kept cached in memory).
        ChangeNotifierProvider(
          create: (ctx) => ServersProvider(ctx.read<ApiService>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) => DashboardProvider(ctx.read<ApiService>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) => ThresholdsProvider(ctx.read<ApiService>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) => InsightsProvider(ctx.read<ApiService>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) => ServerLogsProvider(ctx.read<ApiService>()),
        ),
      ],
      child: const SentryOpsApp(),
    ),
  );
}

class AppState extends ChangeNotifier {
  int _selectedTab = 0;
  int get selectedTab => _selectedTab;
  set selectedTab(int i) {
    _selectedTab = i;
    notifyListeners();
  }
}

class SentryOpsApp extends StatelessWidget {
  const SentryOpsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SentryOps',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: '/',
      onGenerateRoute: (settings) {
        if (settings.name == '/') {
          return MaterialPageRoute(builder: (_) => const LoginScreen());
        }
        if (settings.name == '/dashboard') {
          return MaterialPageRoute(builder: (_) => const Shell());
        }
        if (settings.name == '/thresholds') {
          return MaterialPageRoute(builder: (_) => const ThresholdsScreen());
        }
        if (settings.name == '/thresholds/new') {
          final args = settings.arguments;
          if (args is AlertThreshold) {
            return MaterialPageRoute(
              builder: (_) => ThresholdFormScreen(threshold: args),
            );
          }
          if (args is Map<String, dynamic>) {
            if (args.containsKey('id')) {
              return MaterialPageRoute(
                builder: (_) => ThresholdFormScreen(
                  threshold: AlertThreshold.fromJson(args),
                ),
              );
            }
            return MaterialPageRoute(
              builder: (_) => ThresholdFormScreen(preset: args),
            );
          }
          return MaterialPageRoute(
            builder: (_) => const ThresholdFormScreen(),
          );
        }
        if (settings.name == '/notifications') {
          return MaterialPageRoute(builder: (_) => const NotificationsScreen());
        }
        if (settings.name == '/settings') {
          return MaterialPageRoute(builder: (_) => const SettingsScreen());
        }
        if (settings.name == '/server-detail') {
          final server = settings.arguments as Server;
          return MaterialPageRoute(
            builder: (_) => ServerDetailScreen(server: server),
          );
        }
        return MaterialPageRoute(builder: (_) => const LoginScreen());
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Shell — hosts the bottom navigation and the three main tabs.
// ---------------------------------------------------------------------------
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, _) {
        return Scaffold(
          // Clean frosted-glass top bar
          appBar: AppBar(
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer,
                    borderRadius: BorderRadius.zero,
                  ),
                  child: const Icon(
                    Icons.shield,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'SentryOps',
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: AppColors.onSurface,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined),
                tooltip: 'Notifications',
                color: AppColors.secondary,
                onPressed: () => Navigator.pushNamed(context, '/notifications'),
              ),
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: 'Settings',
                color: AppColors.secondary,
                onPressed: () => Navigator.pushNamed(context, '/settings'),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (child, animation) {
              return FadeTransition(opacity: animation, child: child);
            },
            child: IndexedStack(
              key: ValueKey<int>(state.selectedTab),
              index: state.selectedTab,
              children: const [
                DashboardScreen(),
                ThresholdsScreen(),
                _InsightsScreen(),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: state.selectedTab,
            onDestinationSelected: (i) => state.selectedTab = i,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard),
                label: 'Overview',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune_outlined),
                selectedIcon: Icon(Icons.tune),
                label: 'Thresholds',
              ),
              NavigationDestination(
                icon: Icon(Icons.auto_awesome_outlined),
                selectedIcon: Icon(Icons.auto_awesome),
                label: 'AI Insights',
              ),
            ],
          ),
          floatingActionButton:
              state.selectedTab == 1
                  ? FloatingActionButton.extended(
                    onPressed: () async {
                      final result = await Navigator.pushNamed(
                        context,
                        '/thresholds/new',
                      );
                      if (result == true && context.mounted) {
                        // Trigger state refresh in threshold list
                      }
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Add Rule'),
                  )
                  : null,
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// AI Insights Copilot — grouped risk, prediction, and one-tap action cards.
// ---------------------------------------------------------------------------
class _InsightsScreen extends StatefulWidget {
  const _InsightsScreen();

  @override
  State<_InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<_InsightsScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeAnimation;
  bool _hasAnimated = false;

  final Set<String> _appliedIds = {};
  final Set<String> _ignoredIds = {};
  final Set<String> _loadingIds = {};
  final Set<String> _ratedIds = {};

  String _recommendationId(Map<String, dynamic> item) {
    final id = item['id'];
    if (id != null) return id.toString();
    if (item['recommendation_id'] != null) {
      return item['recommendation_id'].toString();
    }
    return '${item['hostname']}_${item['metric']}';
  }

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeInOut,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<InsightsProvider>().loadData();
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
    return Consumer<InsightsProvider>(
      builder: (context, provider, _) {
        final data = provider.data;
        final isLoading = provider.isLoading;
        final error = provider.error;

        _maybeForwardAnimation(data.isNotEmpty);

        if (isLoading && data.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (error != null && data.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.cloud_off_outlined,
                    size: 64,
                    color: AppColors.secondary.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'AI Service Offline',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    error,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(color: AppColors.secondary),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: () =>
                        provider.loadData(forceRefresh: true),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try Again'),
                  ),
                ],
              ),
            ),
          );
        }
    final summary = _map(data['summary']);
    final priorityServers = _mapList(data['priority_servers']);
    final topActions = _mapList(data['top_actions']);
    final anomalies = _mapList(data['anomalies']);
    final suggestions = _mapList(data['threshold_suggestions']);
    final forecast = _mapList(data['volume_forecast']);
    final projections = _mapList(data['disk_usage_projection']);
    final predictiveAlerts = _mapList(data['predictive_alerts']);
    final peerWarnings = _mapList(data['peer_warnings']);
    final topAction =
        topActions.isNotEmpty
            ? _map(topActions.first['action'])
            : <String, dynamic>{};

    return RefreshIndicator(
      onRefresh: _load,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Stack(
          children: [
            Positioned(
              top: -120,
              right: -90,
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primaryContainer.withValues(alpha: 0.09),
                ),
              ),
            ),
            Positioned(
              top: 260,
              left: -100,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primaryFixed.withValues(alpha: 0.24),
                ),
              ),
            ),
            ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              children: [
                _heroBanner(summary, topAction),
                const SizedBox(height: 16),
                _actionBar(topAction),
                if (predictiveAlerts.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  ...predictiveAlerts.map(
                    (a) => _predictiveAlertCard(a),
                  ),
                ],
                if (peerWarnings.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  ...peerWarnings.map(
                    (w) => _peerWarningCard(w),
                  ),
                ],
                const SizedBox(height: 24),
                _sectionHeader(
                  'Priority servers',
                  Icons.insights,
                  AppColors.primary,
                ),
                const SizedBox(height: 12),
                if (priorityServers.isEmpty)
                  _emptyCard(
                    'No servers need intervention right now.',
                    Icons.check_circle_outline,
                    AppColors.success,
                  )
                else
                  ...priorityServers.map(
                    (server) => _priorityServerCard(server),
                  ),
                const SizedBox(height: 24),
                _sectionHeader(
                  'Recommended thresholds',
                  Icons.tune,
                  AppColors.secondary,
                ),
                const SizedBox(height: 12),
                if (suggestions.isEmpty)
                  _emptyCard(
                    'No recommendations yet. Collect more runs.',
                    Icons.info_outline,
                    AppColors.secondary,
                  )
                else
                  ...suggestions.map(
                    (suggestion) => _thresholdCard(suggestion),
                  ),
                const SizedBox(height: 24),
                _sectionHeader(
                  'Detected anomalies',
                  Icons.radar,
                  AppColors.secondary,
                ),
                const SizedBox(height: 12),
                if (anomalies.isEmpty)
                  _emptyCard(
                    'All clear. No sync pattern anomalies.',
                    Icons.check_circle,
                    AppColors.success,
                  )
                else
                  ...anomalies.take(4).map((anomaly) => _anomalyCard(anomaly)),
                const SizedBox(height: 24),
                _sectionHeader(
                  'Forecast & pressure',
                  Icons.trending_up,
                  AppColors.secondary,
                ),
                const SizedBox(height: 12),
                if (forecast.isEmpty && projections.isEmpty)
                  _emptyCard(
                    'Not enough data points yet (requires 14+ days).',
                    Icons.auto_graph,
                    AppColors.secondary,
                  )
                else ...[
                  if (projections.isNotEmpty)
                    _projectionCard(projections.first),
                  if (forecast.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _forecastCard(forecast),
                  ],
                ],
                const SizedBox(height: 20),
              ],
            ),
          ],
        ),
      ),
    );
    },
  );
  }

  Future<void> _load() async {
    if (!mounted) return;
    await context.read<InsightsProvider>().loadData(forceRefresh: true);
  }

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return <String, dynamic>{};
  }

  List<Map<String, dynamic>> _mapList(dynamic value) {
    if (value is! List) {
      return <Map<String, dynamic>>[];
    }
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  String _text(dynamic value, {String fallback = '—'}) {
    if (value == null) {
      return fallback;
    }
    return value.toString();
  }

  double _double(dynamic value, {double fallback = 0}) {
    if (value == null) {
      return fallback;
    }
    return double.tryParse(value.toString()) ?? fallback;
  }

  int _int(dynamic value, {int fallback = 0}) {
    if (value == null) {
      return fallback;
    }
    return int.tryParse(value.toString()) ?? fallback;
  }

  String _formatBytes(dynamic value) {
    final bytes = _double(value);
    return '${(bytes / 1e9).toStringAsFixed(1)} GB';
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'recent';
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return value.toString();
    return '${parsed.year}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
  }

  Color _severityColor(String severity) {
    switch (severity) {
      case 'critical':
        return AppColors.error;
      case 'high':
        return Colors.deepOrange;
      case 'medium':
        return Colors.orange;
      default:
        return AppColors.success;
    }
  }

  String _metricLabel(String metric) {
    switch (metric) {
      case 'volume_bytes':
        return 'Backup volume';
      case 'duration_seconds':
        return 'Duration';
      case 'failure_rate':
        return 'Failure rate';
      default:
        return metric.replaceAll('_', ' ');
    }
  }

  Future<void> _openThreshold(Map<String, dynamic>? action) async {
    if (action == null || action.isEmpty) {
      Navigator.pushNamed(context, '/thresholds');
      return;
    }

    final preset = {
      'server_id': action['server_id'],
      'metric': action['metric'],
      'operator': action['operator'],
      'value': action['value'],
    };
    await Navigator.pushNamed(context, '/thresholds/new', arguments: preset);
  }

  Widget _confidenceBadge(double confidence) {
    Color badgeColor;
    IconData badgeIcon;
    String badgeLabel;
    if (confidence >= 0.8) {
      badgeColor = AppColors.success;
      badgeIcon = Icons.check_circle;
      badgeLabel = 'High confidence';
    } else if (confidence >= 0.5) {
      badgeColor = Colors.amber.shade700;
      badgeIcon = Icons.warning_amber_rounded;
      badgeLabel = 'Medium confidence';
    } else {
      badgeColor = AppColors.error;
      badgeIcon = Icons.circle;
      badgeLabel = 'Low confidence';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: badgeColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(badgeIcon, size: 11, color: badgeColor),
          const SizedBox(width: 4),
          Text(
            '${(confidence * 100).toInt()}% $badgeLabel',
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: badgeColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _predictiveAlertCard(Map<String, dynamic> alert) {
    final severity = _text(alert['severity'], fallback: 'medium');
    final isHigh = severity == 'high' || severity == 'critical';
    final bgColor = isHigh ? AppColors.errorContainer : Colors.orange.shade50;
    final fgColor = isHigh ? AppColors.error : Colors.orange.shade700;
    final icon = isHigh ? Icons.warning_amber_rounded : Icons.access_time;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: fgColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fgColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${isHigh ? 'High' : 'Medium'} risk alert',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: fgColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _text(alert['predicted_timeframe']),
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: fgColor.withValues(alpha: 0.8),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _text(alert['reason']),
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.secondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _peerWarningCard(Map<String, dynamic> warning) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primaryContainer.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            color: AppColors.primary,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _text(warning['hostname']),
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _text(warning['issue']),
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.secondary,
                  ),
                ),
                if (warning['recommendation'] != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    _text(warning['recommendation']),
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _starRating(Map<String, dynamic> suggestion) {
    final recId = _recommendationId(suggestion);
    final alreadyRated = _ratedIds.contains(recId);
    int currentRating = alreadyRated ? _int(suggestion['_localRating']) : 0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          alreadyRated ? 'Rated' : 'Rate:',
          style: GoogleFonts.inter(
            fontSize: 11,
            color: AppColors.outline,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 6),
        ...List.generate(5, (i) {
          final starIdx = i + 1;
          return GestureDetector(
            onTap: alreadyRated
                ? null
                : () async {
                    setState(() {
                      suggestion['_localRating'] = starIdx;
                      _ratedIds.add(recId);
                    });
                    final provider = context.read<InsightsProvider>();
                    await provider.rateRecommendation(
                      recId,
                      rating: starIdx,
                      wasHelpful: starIdx >= 4,
                    );
                  },
            child: Padding(
              padding: const EdgeInsets.only(right: 2),
              child: Icon(
                starIdx <= currentRating
                    ? Icons.star
                    : Icons.star_outline,
                size: 18,
                color: starIdx <= currentRating
                    ? Colors.amber
                    : AppColors.outline,
              ),
            ),
          );
        }),
      ],
    );
  }

  Future<void> _suppressAnomaly(Map<String, dynamic> anomaly) async {
    final reasonController = TextEditingController();
    final result = await showModalBottomSheet<bool>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Suppress anomaly',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Mark this anomaly as normal behavior to prevent future alerts.',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: reasonController,
                decoration: const InputDecoration(
                  labelText: 'Reason',
                  hintText: 'This is normal because...',
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Submit'),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (result == true && mounted) {
      final reason = reasonController.text.trim();
      if (reason.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please provide a reason')),
        );
        return;
      }
      final api = context.read<ApiService>();
      final metric = _text(anomaly['metric'], fallback: 'volume_copied_bytes');
      final fval = _double(anomaly['feature_value']);
      final ok = await api.whitelistAnomaly(
        _int(anomaly['server_id']),
        metric,
        'eq',
        fval,
        reason,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok ? 'Anomaly suppressed' : 'Failed to suppress',
            ),
          ),
        );
      }
    }
  }

  Widget _actionButtons(Map<String, dynamic> action) {
    final recId = _recommendationId(action);
    final isApplied = _appliedIds.contains(recId);
    final isIgnored = _ignoredIds.contains(recId);
    final isLoading = _loadingIds.contains(recId);

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          if (isApplied)
            _pill('Applied', Icons.check_circle, AppColors.success)
          else if (isIgnored)
            _pill('Ignored', Icons.cancel_outlined, AppColors.error)
          else ...[
            SizedBox(
              height: 32,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  backgroundColor: AppColors.success.withValues(alpha: 0.12),
                  foregroundColor: AppColors.success,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                onPressed: isLoading
                    ? null
                    : () async {
                        setState(() => _loadingIds.add(recId));
                        await context
                            .read<InsightsProvider>()
                            .applyRecommendation(recId, action);
                        if (mounted) {
                          setState(() {
                            _loadingIds.remove(recId);
                            _appliedIds.add(recId);
                          });
                        }
                      },
                icon: isLoading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check, size: 14),
                label: Text(
                  isLoading ? '' : 'Apply',
                  style: GoogleFonts.inter(fontSize: 12),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 32,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  foregroundColor: AppColors.error,
                  side: BorderSide(color: AppColors.error.withValues(alpha: 0.3)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                onPressed: isLoading
                    ? null
                    : () async {
                        setState(() => _loadingIds.add(recId));
                        await context
                            .read<InsightsProvider>()
                            .ignoreRecommendation(recId);
                        if (mounted) {
                          setState(() {
                            _loadingIds.remove(recId);
                            _ignoredIds.add(recId);
                          });
                        }
                      },
                icon: isLoading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.close, size: 14),
                label: Text(
                  isLoading ? '' : 'Ignore',
                  style: GoogleFonts.inter(fontSize: 12),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _modelStatusCard(Map<String, dynamic> failureRisk) {
    final available = failureRisk['model_available'] == true;
    final predictions = _mapList(failureRisk['predictions']);
    final message = available
        ? '${predictions.length} server predictions from logistic regression'
        : 'Train and mount failure_logistic.joblib to enable predictions';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: available ? AppColors.successContainer : AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: available ? AppColors.success.withValues(alpha: .35) : AppColors.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(available ? Icons.model_training : Icons.info_outline, color: available ? AppColors.success : AppColors.secondary),
          const SizedBox(width: 10),
          Expanded(child: Text(available ? 'Trained failure model active' : 'Statistical insights active', style: GoogleFonts.inter(fontWeight: FontWeight.w700))),
          const SizedBox(width: 8),
          Flexible(child: Text(message, textAlign: TextAlign.right, maxLines: 2, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontSize: 11, color: AppColors.secondary))),
        ],
      ),
    );
  }
  Widget _heroBanner(Map<String, dynamic> summary, Map<String, dynamic> topAction) {
    final status = _text(summary['status'], fallback: 'watch');
    final headline = _text(
      summary['headline'],
      fallback: 'AI is watching for drift',
    );
    final subheadline = _text(
      summary['subheadline'],
      fallback:
          'The model is grouping anomalies, threshold opportunities, and forecast pressure.',
    );
    final topActionLabel = _text(topAction['label'], fallback: 'Create a recommended alert');
    final topActionSummary = _text(topAction['summary'], fallback: 'Let AI create the best guardrail for the most at-risk server.');

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.outline.withValues(alpha: 0.4)),
        boxShadow: ambientShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.auto_awesome, color: AppColors.primary, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      'AI SUMMARY',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.08,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                status.toUpperCase(),
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            headline,
            style: GoogleFonts.inter(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.28,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            subheadline,
            style: GoogleFonts.inter(
              fontSize: 14,
              height: 1.5,
              color: AppColors.secondary,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: _miniStat('Risk servers', _text(summary['at_risk_servers'], fallback: '0'))),
              const SizedBox(width: 12),
              Expanded(child: _miniStat('Critical', _text(summary['critical_servers'], fallback: '0'))),
              const SizedBox(width: 12),
              Expanded(child: _miniStat('Confidence', '${_int(summary['confidence'], fallback: 0)}%')),
            ],
          ),
          if (summary['recommendation_count'] != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: AppColors.tertiaryContainer.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.tertiary.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_awesome,
                    size: 16,
                    color: AppColors.tertiary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${_int(summary['recommendation_count'])} recommendations available',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.tertiary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primaryContainer.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  topActionLabel,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  topActionSummary,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.secondary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.icon(
                onPressed: () => _openThreshold(topAction),
                icon: const Icon(Icons.flash_on),
                label: const Text('Apply recommendation'),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.pushNamed(context, '/thresholds'),
                icon: const Icon(Icons.tune),
                label: const Text('Review thresholds'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11,
              color: AppColors.secondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionBar(Map<String, dynamic> topAction) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.outline),
        boxShadow: ambientShadow,
      ),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: () => _openThreshold(topAction),
              icon: const Icon(Icons.flash_on),
              label: const Text('Create alert'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => Navigator.pushNamed(context, '/thresholds'),
              icon: const Icon(Icons.tune),
              label: const Text('Thresholds'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, IconData icon, Color iconColor) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: iconColor, size: 18),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'AI prioritized',
              style: GoogleFonts.inter(
                fontSize: 11,
                color: AppColors.outline,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _emptyCard(String message, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.outline),
        boxShadow: ambientShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.inter(
                color: AppColors.secondary,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _priorityServerCard(Map<String, dynamic> server) {
    final severity = _text(server['severity'], fallback: 'low');
    final severityColor = _severityColor(severity);
    final signals = _mapList(server['signals']);
    final actions = _mapList(server['recommended_actions']);
    final action = actions.isNotEmpty ? actions.first : <String, dynamic>{};
    final score = _int(server['risk_score']);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.outline.withValues(alpha: 0.18)),
        boxShadow: ambientShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openThreshold(action),
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: severityColor.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.dns_outlined,
                        color: severityColor,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _text(server['hostname'], fallback: 'Server'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: severityColor.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'RISK $score',
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.06,
                                    color: severityColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _text(
                              server['summary'],
                              fallback: 'No summary available.',
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppColors.secondary,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _pill(
                      '${_int(server['anomaly_count'])} anomalies',
                      Icons.warning_amber_rounded,
                      severityColor,
                    ),
                    _pill(
                      '${_int(server['failed_count'])} failed runs',
                      Icons.error_outline,
                      AppColors.error,
                    ),
                    if (server['failure_rate'] != null)
                      _pill(
                        '${_double(server['failure_rate']).toStringAsFixed(1)}% failure rate',
                        Icons.percent,
                        AppColors.primary,
                      ),
                  ],
                ),
                if (signals.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Signals',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.outline,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...signals.take(2).map((signal) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.bolt, size: 14, color: severityColor),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _text(
                                signal['detail'],
                                fallback: _text(signal['label']),
                              ),
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: AppColors.secondary,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _openThreshold(action),
                        icon: const Icon(Icons.auto_awesome),
                        label: Text(
                          _text(action['label'], fallback: 'Create alert'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        onPressed:
                            () => Navigator.pushNamed(context, '/thresholds'),
                        child: const Text(
                          'Review',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ...actions.map((a) => _actionButtons(a)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(String label, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _thresholdCard(Map<String, dynamic> suggestion) {
    final metric = _text(suggestion['metric']);
    final operator = _text(suggestion['operator']);
    final action = {
      'server_id': suggestion['server_id'],
      'metric': suggestion['metric'],
      'operator': suggestion['operator'],
      'value': suggestion['value'],
    };

    final displayValue =
        metric == 'volume_bytes'
            ? _formatBytes(suggestion['value'])
            : metric == 'failure_rate'
            ? '${(_double(suggestion['value']) <= 1 ? _double(suggestion['value']) * 100 : _double(suggestion['value'])).toStringAsFixed(0)}%'
            : _text(suggestion['value']);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.outline.withValues(alpha: 0.18)),
        boxShadow: ambientShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.primaryContainer.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.lightbulb_outline,
                color: AppColors.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Alert when ${_metricLabel(metric)} $operator $displayValue',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _text(suggestion['rationale']),
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: AppColors.secondary,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.1,
                        ),
                        foregroundColor: AppColors.primary,
                      ),
                      onPressed: () => _openThreshold(action),
                      child: const Text('Apply rule'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _starRating(suggestion),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _anomalyCard(Map<String, dynamic> anomaly) {
    final confidence = anomaly['confidence'];
    final confidenceValue =
        confidence is double
            ? confidence
            : double.tryParse(confidence?.toString() ?? '');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.12)),
        boxShadow: ambientShadow,
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.errorContainer,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.warning_rounded,
                        color: AppColors.error,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _text(anomaly['hostname'], fallback: 'Server'),
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _text(anomaly['reason']),
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppColors.secondary,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_text(anomaly['status']).toUpperCase()} · ${_formatBytes(anomaly['volume_copied_bytes'])}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: AppColors.outline,
                            ),
                          ),
                          if (confidenceValue != null) ...[
                            const SizedBox(height: 8),
                            _confidenceBadge(confidenceValue),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton(
                icon: const Icon(Icons.not_interested, size: 18),
                tooltip: 'Suppress',
                color: AppColors.secondary,
                onPressed: () => _suppressAnomaly(anomaly),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _projectionCard(Map<String, dynamic> projection) {
    final current = _double(projection['current_cumulative_bytes']);
    final projected = _double(projection['projected_cumulative_bytes']);
    final slope = _double(projection['trend_slope_per_day']);
    final pressureColor =
        projected > current ? AppColors.primary : AppColors.success;
    final change =
        projected > current
            ? '+${((projected - current) / 1e9).toStringAsFixed(1)} GB'
            : 'Stable';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: pressureColor.withValues(alpha: 0.12)),
        boxShadow: ambientShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  _text(projection['hostname'], fallback: 'Server'),
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                change,
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: pressureColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Current ${_formatBytes(current)} → projected ${_formatBytes(projected)}',
            style: GoogleFonts.inter(fontSize: 12, color: AppColors.secondary),
          ),
          const SizedBox(height: 8),
          Text(
            slope > 0
                ? 'Capacity pressure is rising by ${_formatBytes(slope.abs())} per day.'
                : 'Capacity pressure is steady or easing.',
            style: GoogleFonts.inter(fontSize: 12, color: AppColors.secondary),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: (projected / (projected + current + 1)).clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: AppColors.surfaceContainer,
              color: pressureColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _forecastCard(List<Map<String, dynamic>> forecast) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.outline.withValues(alpha: 0.18)),
        boxShadow: ambientShadow,
      ),
      child: Column(
        children:
            forecast.take(5).map<Widget>((item) {
              final hostname = _text(item['hostname'], fallback: 'Server');
              final volBytes = _double(item['forecast_volume_bytes']);
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            hostname,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          _formatBytes(volBytes),
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Day: ${_formatDate(item['day'])}',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.outline,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: (volBytes / 1e10).clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: AppColors.surfaceContainer,
                        color: AppColors.primaryContainer,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
      ),
    );
  }
}
