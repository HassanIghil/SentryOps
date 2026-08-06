import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'l10n/generated/app_localizations.dart';
import 'models/alert_threshold.dart';
import 'models/server.dart';
import 'providers/dashboard_provider.dart';
import 'providers/insights_provider.dart';
import 'providers/locale_provider.dart';
import 'providers/server_logs_provider.dart';
import 'providers/servers_provider.dart';
import 'providers/thresholds_provider.dart';
import 'screens/dashboard_screen.dart';
import 'screens/insights_screen.dart';
import 'screens/login_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/server_detail_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/threshold_form_screen.dart';
import 'screens/thresholds_screen.dart';
import 'screens/verify_email_screen.dart';
import 'services/api_service.dart';
import 'services/connectivity_service.dart';
import 'services/notification_service.dart';
import 'services/push_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.init();
  await PushService.init();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        Provider<ApiService>(create: (_) => ApiService()),
        // Per-domain data providers. Created once here so their state
        // survives across screen navigations (kept cached in memory).
        ChangeNotifierProvider(
          create: (ctx) => ServersProvider(ctx.read<ApiService>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) => ThresholdsProvider(ctx.read<ApiService>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) => DashboardProvider(ctx.read<ApiService>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) => InsightsProvider(ctx.read<ApiService>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) => ServerLogsProvider(ctx.read<ApiService>()),
        ),
        ChangeNotifierProvider(create: (_) => ConnectivityService.instance),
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
    return Consumer<LocaleProvider>(
      builder: (context, localeProvider, _) {
        if (!localeProvider.initialized) {
          localeProvider.init();
        }
        return MaterialApp(
          title: 'SentryOps',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          locale: localeProvider.locale,
          supportedLocales: LocaleProvider.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          navigatorKey: PushService.navigatorKey,
          initialRoute: '/',
          onGenerateRoute: (settings) {
            if (settings.name == '/') {
              return MaterialPageRoute(builder: (_) => const SplashScreen());
            }
            if (settings.name == '/login') {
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
                    builder:
                        (_) => ThresholdFormScreen(
                          threshold: AlertThreshold.fromJson(args),
                        ),
                  );
                }
                return MaterialPageRoute(
                  builder: (_) => ThresholdFormScreen(preset: args),
                );
              }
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
  Map<String, dynamic>? _user;
  bool _verifyingBusy = false;
  DateTime? _lastBackPressed;

  @override
  void initState() {
    super.initState();
    _loadUser();
    PushService.pendingOpen.addListener(_onPendingNotification);
    // A notification tapped while the app was killed sets the pending flag
    // before the Shell exists; consume it once the first frame is up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (PushService.hasPendingOpen) {
        PushService.openNotifications(context);
      }
    });
  }

  @override
  void dispose() {
    PushService.pendingOpen.removeListener(_onPendingNotification);
    super.dispose();
  }

  void _onPendingNotification() {
    if (!PushService.hasPendingOpen) return;
    PushService.openNotifications(context);
  }

  Future<void> _loadUser() async {
    final api = context.read<ApiService>();
    final user = await api.getUser();
    if (mounted) setState(() => _user = user);
    if (user != null) {
      PushService.registerToken(api);
    }
  }

  Future<void> _resendVerification() async {
    final email = _user?['email'] as String?;
    if (email == null) return;
    setState(() => _verifyingBusy = true);
    await context.read<ApiService>().resendVerification(email);
    if (!mounted) return;
    setState(() => _verifyingBusy = false);
    final verified = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => VerifyEmailScreen(email: email)),
    );
    if (verified == true && mounted) {
      _loadUser();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, _) {
        final emailVerified = _user?['email_verified_at'] != null;
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            // First back press: hint. Second press within 2s: exit the app.
            final now = DateTime.now();
            if (_lastBackPressed != null &&
                now.difference(_lastBackPressed!).inMilliseconds < 2000) {
              SystemNavigator.pop();
              return;
            }
            _lastBackPressed = now;
            HapticFeedback.mediumImpact();
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  behavior: SnackBarBehavior.floating,
                  duration: const Duration(milliseconds: 2000),
                  content: Text(AppLocalizations.of(context).tapBackAgainToExit),
                ),
              );
          },
          child: Scaffold(
            // Clean frosted-glass top bar
            appBar: AppBar(
              automaticallyImplyLeading: false,
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Image.asset(
                      'assets/logos/sentryops_splash_logo.png',
                      fit: BoxFit.cover,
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
                  tooltip: AppLocalizations.of(context).notifications,
                  color: AppColors.secondary,
                  onPressed:
                      () => Navigator.pushNamed(context, '/notifications'),
                ),
                IconButton(
                  icon: const Icon(Icons.settings_outlined),
                  tooltip: AppLocalizations.of(context).settings,
                  color: AppColors.secondary,
                  onPressed: () => Navigator.pushNamed(context, '/settings'),
                ),
                const SizedBox(width: 4),
              ],
            ),
            body: Column(
              children: [
                Consumer<ConnectivityService>(
                  builder: (context, connectivity, _) {
                    if (!connectivity.isOffline) {
                      return const SizedBox.shrink();
                    }
                    final lastSync = connectivity.lastSuccessfulSync;
                    final String text;
                    if (lastSync == null) {
                      text = AppLocalizations.of(context).offlineServerUnreachable;
                    } else {
                      final isRecent =
                          DateTime.now().difference(lastSync).inHours < 24;
                      text = AppLocalizations.of(context).offlineShowingDataTime(
                            isRecent
                                ? DateFormat('HH:mm').format(lastSync)
                                : DateFormat('MMM d, HH:mm').format(lastSync),
                          );
                    }
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      color: Colors.amber.shade100,
                      child: Row(
                        children: [
                          Icon(
                            Icons.wifi_off,
                            size: 18,
                            color: Colors.amber.shade900,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              text,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.amber.shade900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                if (!emailVerified && _user != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    color: Colors.orange.shade50,
                    child: Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          size: 18,
                          color: Colors.orange.shade700,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            AppLocalizations.of(context).emailNotVerified,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.orange.shade800,
                            ),
                          ),
                        ),
                        SizedBox(
                          height: 32,
                          child: TextButton(
                            onPressed:
                                _verifyingBusy ? null : _resendVerification,
                            child:
                                _verifyingBusy
                                    ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                    : Text(
                                      AppLocalizations.of(context).verify,
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: AnimatedSwitcher(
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
                        InsightsScreen(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: state.selectedTab,
              onDestinationSelected: (i) => state.selectedTab = i,
              destinations: [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard),
                  label: AppLocalizations.of(context).overview,
                ),
                NavigationDestination(
                  icon: Icon(Icons.tune_outlined),
                  selectedIcon: Icon(Icons.tune),
                  label: AppLocalizations.of(context).thresholds,
                ),
                NavigationDestination(
                  icon: Icon(Icons.auto_awesome_outlined),
                  selectedIcon: Icon(Icons.auto_awesome),
                  label: AppLocalizations.of(context).aiInsights,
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
label: Text(AppLocalizations.of(context).addRule),
                    )
                    : null,
          ),
        );
      },
    );
  }
}
