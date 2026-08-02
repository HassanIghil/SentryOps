import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

/// Full-screen launch splash: brand logo on the navy gradient while the app
/// warms up, then routes to the dashboard when a stored session is still
/// valid, or to login otherwise.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const _minDisplay = Duration(milliseconds: 1500);

  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _controller.forward();

    final api = context.read<ApiService>();
    _decideDestination(api);
  }

  Future<void> _decideDestination(ApiService api) async {
    // Wait for the stored session to be restored before checking.
    await api.sessionReady;
    if (!mounted) return;

    // No saved token: nothing to validate - go to login immediately.
    if (!api.hasToken) {
      _timer = Timer(_minDisplay, _goToLogin);
      return;
    }

    final results = await Future.wait<Object?>([
      api.checkSession(),
      Future<void>.delayed(_minDisplay),
    ]);
    if (!mounted) return;

    final status = results.first as SessionStatus;
    switch (status) {
      case SessionStatus.valid:
        Navigator.pushReplacementNamed(context, '/dashboard');
      case SessionStatus.invalid:
        Navigator.pushReplacementNamed(context, '/login');
      case SessionStatus.offline:
        // Server unreachable is not a dead session: keep the user in and
        // let the offline banner explain the situation.
        Navigator.pushReplacementNamed(context, '/dashboard');
    }
  }

  void _goToLogin() {
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, '/login');
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.primary, AppColors.tertiary],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FadeTransition(
                opacity: _fade,
                child: ScaleTransition(
                  scale: _scale,
                  child: Image.asset(
                    'assets/logos/sentryops_splash_logo.png',
                    width: 150,
                    height: 150,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              FadeTransition(
                opacity: _fade,
                child: Text(
                  'SentryOps',
                  style: GoogleFonts.inter(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              FadeTransition(
                opacity: _fade,
                child: Text(
                  'AI-powered backup monitoring',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.75),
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
