import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'models/server.dart';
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
          return MaterialPageRoute(builder: (_) => const ThresholdFormScreen());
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
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.shield, color: Colors.white, size: 16),
                ),
                const SizedBox(width: 10),
                Text(
                  'SentryOps',
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: AppColors.primary,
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
          floatingActionButton: state.selectedTab == 1
              ? FloatingActionButton.extended(
                  onPressed: () async {
                    final result = await Navigator.pushNamed(context, '/thresholds/new');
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
// AI Insights Copilot — premium hero banner + bento grid layout.
// ---------------------------------------------------------------------------
class _InsightsScreen extends StatefulWidget {
  const _InsightsScreen();

  @override
  State<_InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<_InsightsScreen> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _data;
  bool _loading = true;
  late final AnimationController _animController;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = CurvedAnimation(parent: _animController, curve: Curves.easeIn);
    _load();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final api = context.read<ApiService>();
      final data = await api.getAiSummary();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
      _animController.forward(from: 0.0);
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_data == null || _data!.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cloud_off_outlined, size: 64, color: AppColors.secondary.withValues(alpha: 0.5)),
            const SizedBox(height: 16),
            Text(
              'AI Service Offline',
              style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.onSurface),
            ),
            const SizedBox(height: 8),
            Text(
              'Verify the FastAPI service is running locally.',
              style: GoogleFonts.inter(color: AppColors.secondary),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      );
    }

    final anomalies = (_data!['anomalies'] as List?) ?? [];
    final suggestions = (_data!['threshold_suggestions'] as List?) ?? [];
    final forecast = (_data!['volume_forecast'] as List?) ?? [];

    return RefreshIndicator(
      onRefresh: _load,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // ── Hero Banner ──
            _heroBanner(),
            const SizedBox(height: 24),

            // ── Anomalies Section ──
            _sectionHeader('Detected Anomalies', Icons.radar, AppColors.secondary),
            const SizedBox(height: 8),
            if (anomalies.isEmpty)
              _emptyCard('All clear. No sync pattern anomalies.', Icons.check_circle, AppColors.success)
            else
              ...anomalies.map<Widget>((a) => _anomalyCard(a)),
            const SizedBox(height: 24),

            // ── Recommendations Section ──
            _sectionHeader('Copilot Recommendations', Icons.lightbulb, AppColors.primary),
            const SizedBox(height: 8),
            if (suggestions.isEmpty)
              _emptyCard('No recommendations yet. Collect more logs.', Icons.info_outline, AppColors.secondary)
            else
              _recommendationsCard(suggestions),
            const SizedBox(height: 24),

            // ── Forecast Section ──
            _sectionHeader('Disk Capacity Forecasts', Icons.timeline, AppColors.secondary),
            const SizedBox(height: 8),
            if (forecast.isEmpty)
              _emptyCard('Not enough data points yet (requires ≥14 days).', Icons.info_outline, AppColors.secondary)
            else
              _forecastCard(forecast),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // ── Hero Banner (gradient card matching the mockup) ──
  Widget _heroBanner() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryContainer, AppColors.primary, Color(0xFF2A1B9E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryContainer.withValues(alpha: 0.3),
            blurRadius: 25,
            offset: const Offset(0, 10),
            spreadRadius: -5,
          ),
        ],
      ),
      child: Stack(
        children: [
          // Decorative glow
          Positioned(
            top: -40,
            right: -30,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.1),
              ),
            ),
          ),
          Positioned(
            bottom: -30,
            left: 10,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primaryFixed.withValues(alpha: 0.15),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.auto_awesome, color: Colors.white, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      'COPILOT ACTIVE',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.08,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'AI Insights',
                style: GoogleFonts.inter(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.02,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Vigilance system is monitoring events across your infrastructure. System health is nominal.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: Colors.white.withValues(alpha: 0.8),
                  height: 1.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, IconData icon, Color iconColor) {
    return Row(
      children: [
        Icon(icon, color: iconColor, size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: -0.3),
        ),
      ],
    );
  }

  Widget _emptyCard(String message, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message, style: GoogleFonts.inter(color: AppColors.secondary, fontSize: 14)),
          ),
        ],
      ),
    );
  }

  // ── Anomaly Card (red left-border accent) ──
  Widget _anomalyCard(dynamic a) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
        boxShadow: ambientShadow,
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            // Red left accent bar
            Container(
              width: 4,
              decoration: const BoxDecoration(
                color: AppColors.error,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(12),
                  bottomLeft: Radius.circular(12),
                ),
              ),
            ),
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
                      child: const Icon(Icons.warning_rounded, color: AppColors.error, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a['hostname'] ?? 'Server',
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            a['reason'] ?? '',
                            style: GoogleFonts.inter(fontSize: 13, color: AppColors.secondary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${a['status'].toString().toUpperCase()} · ${(a['volume_copied_bytes'] / 1e9).toStringAsFixed(2)} GB',
                            style: GoogleFonts.inter(fontSize: 11, color: AppColors.outline),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Recommendations Card (list inside a white card) ──
  Widget _recommendationsCard(List suggestions) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
        boxShadow: ambientShadow,
      ),
      child: Column(
        children: suggestions.asMap().entries.map<Widget>((entry) {
          final i = entry.key;
          final s = entry.value;
          final String metricLabel = s['metric'] == 'volume_bytes'
              ? 'Volume'
              : s['metric'] == 'duration_seconds'
                  ? 'Duration'
                  : s['metric'] == 'failure_rate'
                      ? 'Failure Rate'
                      : s['metric'];
          final String operatorSymbol = s['operator'] == 'lt'
              ? '<'
              : s['operator'] == 'gt'
                  ? '>'
                  : s['operator'];
          final String displayVal = s['metric'] == 'volume_bytes'
              ? '${(s['value'] / 1e9).toStringAsFixed(1)} GB'
              : s['metric'] == 'failure_rate'
                  ? '${(s['value'] * 100).toStringAsFixed(0)}%'
                  : '${s['value']}';

          return Column(
            children: [
              Padding(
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
                      child: const Icon(Icons.lightbulb_outline, color: AppColors.primary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Alert if $metricLabel $operatorSymbol $displayVal',
                            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            s['rationale'] ?? '',
                            style: GoogleFonts.inter(fontSize: 13, color: AppColors.secondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (i < suggestions.length - 1) Divider(height: 1, color: Colors.black.withValues(alpha: 0.05)),
            ],
          );
        }).toList(),
      ),
    );
  }

  // ── Forecast Card (progress bars) ──
  Widget _forecastCard(List forecast) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
        boxShadow: ambientShadow,
      ),
      child: Column(
        children: forecast.take(5).map<Widget>((f) {
          final hostname = f['hostname'] ?? 'Server';
          final volGB = (f['forecast_volume_bytes'] / 1e9).toStringAsFixed(2);
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(hostname, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
                    Text(
                      '$volGB GB',
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text('Day: ${f['day']}', style: GoogleFonts.inter(fontSize: 11, color: AppColors.outline)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: (f['forecast_volume_bytes'] / 1e10).clamp(0.0, 1.0),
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
