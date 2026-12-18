import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../l10n/generated/app_localizations.dart';
import '../services/api_service.dart';
import '../services/biometric_service.dart';
import '../services/push_service.dart';
import '../theme/app_theme.dart';
import 'forgot_password_screen.dart';
import 'two_factor_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  final _email = TextEditingController(text: 'hassanighil4@gmail.com');
  final _password = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  String? _error;
  late final AnimationController _animController;
  late final Animation<double> _fadeAnimation;

  bool _biometricAvailable = false;
  bool _biometricEnabled = false;
  BiometricKind _biometricKind = BiometricKind.unknown;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeAnimation = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();
    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    final supported = await BiometricService.isSupported();
    if (!supported || !mounted) return;
    final kind = await BiometricService.enrolledKind();
    final enabled = await BiometricService.enabled;
    if (!mounted) return;
    setState(() {
      _biometricAvailable = kind != BiometricKind.unknown;
      _biometricKind = kind;
      _biometricEnabled = enabled && _biometricAvailable;
    });
  }

  Future<void> _login() async {
    final l10n = AppLocalizations.of(context);
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() {
        _error = l10n.enterEmailAddress;
        _loading = false;
      });
      return;
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() {
        _error = l10n.enterValidEmail;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = context.read<ApiService>();
    final result = await api.login(email, _password.text);
    if (!mounted) return;
    if (result.success && result.requiresTwoFactor) {
      final partialToken = result.partialToken;
      if (partialToken == null) {
        setState(() { _error = l10n.authErrorTryAgain; _loading = false; });
        return;
      }
      final loggedIn = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => TwoFactorScreen(partialToken: partialToken),
        ),
      );
      if (loggedIn == true && mounted) {
        await _onAuthenticated(email, _password.text);
      } else if (mounted) {
        setState(() => _loading = false);
      }
      return;
    }
    if (result.success) {
      await _onAuthenticated(email, _password.text);
    } else {
      setState(() {
        _error = result.error ?? l10n.invalidEmailOrPassword;
        _loading = false;
      });
    }
  }

  /// Shared post-login path: register push token, optionally offer
  /// biometrics, then go to the dashboard.
  Future<void> _onAuthenticated(String email, String password) async {
    await PushService.registerToken(context.read<ApiService>());
    if (!mounted) return;
    if (_biometricAvailable && !_biometricEnabled) {
      await _maybeOfferBiometrics(email, password);
      if (!mounted) return;
    }
    Navigator.pushNamedAndRemoveUntil(context, '/dashboard', (route) => false);
  }

  Future<void> _maybeOfferBiometrics(String email, String password) async {
    final l10n = AppLocalizations.of(context);
    if (await BiometricService.promptShown) return;
    await BiometricService.setPromptShown(true);
    if (!mounted) return;

    final enable = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final kind = _biometricKind;
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  kind == BiometricKind.face
                      ? Icons.face_outlined
                      : Icons.fingerprint,
                  size: 34,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.enableBiometricTitle,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                kind == BiometricKind.face
                    ? l10n.enableBiometricFaceSubtitle
                    : l10n.enableBiometricSubtitle,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.secondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: () => Navigator.pop(sheetContext, true),
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    l10n.enable,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.pop(sheetContext, false),
                child: Text(
                  l10n.notNow,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondary,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (enable == true && mounted) {
      await BiometricService.saveCredentials(email, password);
      await BiometricService.setEnabled(true);
      setState(() => _biometricEnabled = true);
    }
  }

  Future<void> _biometricLogin() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });

    final api = context.read<ApiService>();
    final ok = await BiometricService.authenticate(reason: l10n.biometricReason);
    if (!mounted) return;
    if (!ok) {
      setState(() => _loading = false);
      return;
    }

    final creds = await BiometricService.readCredentials();
    if (creds == null) {
      await BiometricService.disable();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _biometricEnabled = false;
        _error = l10n.biometricCredentialsInvalid;
      });
      return;
    }

    final result = await api.login(creds.email, creds.password);
    if (!mounted) return;

    if (result.success && result.requiresTwoFactor) {
      final partialToken = result.partialToken;
      if (partialToken == null) {
        setState(() { _error = l10n.authErrorTryAgain; _loading = false; });
        return;
      }
      final loggedIn = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => TwoFactorScreen(partialToken: partialToken),
        ),
      );
      if (loggedIn == true && mounted) {
        await _onAuthenticated(creds.email, creds.password);
      } else if (mounted) {
        setState(() => _loading = false);
      }
      return;
    }

    if (result.success) {
      await _onAuthenticated(creds.email, creds.password);
    } else {
      // Stored credentials were rejected (password changed server-side):
      // wipe the vault and fall back to the password form.
      await BiometricService.disable();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _biometricEnabled = false;
        _error = l10n.biometricCredentialsInvalid;
      });
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.of(context).viewInsets.bottom;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.primary.withValues(alpha: 0.06),
              AppColors.background,
              AppColors.tertiary.withValues(alpha: 0.05),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -90,
              right: -70,
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.primary.withValues(alpha: 0.10),
                      AppColors.primary.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -110,
              left: -80,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.tertiary.withValues(alpha: 0.08),
                      AppColors.tertiary.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(24, 32, 24, 24 + keyboardInset),
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 400),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: AppColors.outline.withValues(alpha: 0.4)),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.outline.withValues(alpha: 0.12),
                            blurRadius: 32,
                            offset: const Offset(0, 14),
                            spreadRadius: -8,
                          ),
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.08),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0.0, end: 1.0),
                              duration: const Duration(milliseconds: 600),
                              curve: Curves.easeOutBack,
                              builder: (context, value, child) {
                                return Transform.scale(
                                  scale: 0.7 + (value * 0.3),
                                  child: Opacity(
                                      opacity: value.clamp(0.0, 1.0),
                                      child: child),
                                );
                              },
                              child: Container(
                                width: 76,
                                height: 76,
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryContainer.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(22),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.primary.withValues(alpha: 0.18),
                                      blurRadius: 24,
                                      offset: const Offset(0, 10),
                                    ),
                                    BoxShadow(
                                      color: AppColors.primary.withValues(alpha: 0.10),
                                      blurRadius: 12,
                                      offset: const Offset(0, 0),
                                    ),
                                  ],
                                ),
                                child: Image.asset(
                                  'assets/logos/sentryops_splash_logo.png',
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'SentryOps',
                              style: GoogleFonts.inter(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                color: AppColors.onSurface,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              AppLocalizations.of(context).tagline,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.02,
                                color: AppColors.secondary,
                              ),
                            ),
                            const SizedBox(height: 32),

                            TextField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                              style: GoogleFonts.inter(fontSize: 14),
                              decoration: InputDecoration(
                                labelText: AppLocalizations.of(context).emailAddress,
                                prefixIcon: const Icon(Icons.email_outlined, size: 20),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                filled: true,
                                fillColor: AppColors.surfaceContainer,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: AppColors.outline.withValues(alpha: 0.35)),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: AppColors.outline.withValues(alpha: 0.35)),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: AppColors.primary.withValues(alpha: 0.5), width: 1.5),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            TextField(
                              controller: _password,
                              obscureText: _obscure,
                              style: GoogleFonts.inter(fontSize: 14),
                              decoration: InputDecoration(
                                labelText: AppLocalizations.of(context).accessPassword,
                                prefixIcon: const Icon(Icons.lock_outline, size: 20),
                                suffixIcon: IconButton(
                                  tooltip: _obscure
                                      ? AppLocalizations.of(context).showPassword
                                      : AppLocalizations.of(context).hidePassword,
                                  icon: Icon(
                                    _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                    size: 20,
                                    color: AppColors.secondary,
                                  ),
                                  onPressed: () => setState(() => _obscure = !_obscure),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                filled: true,
                                fillColor: AppColors.surfaceContainer,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: AppColors.outline.withValues(alpha: 0.35)),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: AppColors.outline.withValues(alpha: 0.35)),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(color: AppColors.primary.withValues(alpha: 0.5), width: 1.5),
                                ),
                              ),
                              onSubmitted: (_) => _loading ? null : _login(),
                            ),

                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
                                ),
                                child: Text(
                                  AppLocalizations.of(context).forgotPasswordQ,
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ),

                            if (_error != null) ...[
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.errorContainer.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.error.withValues(alpha: 0.2)),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.error_outline, color: AppColors.error, size: 18),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _error!,
                                        style: GoogleFonts.inter(color: AppColors.error, fontSize: 13, fontWeight: FontWeight.w500),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            const SizedBox(height: 20),

                            SizedBox(
                              width: double.infinity,
                              height: 52,
                              child: FilledButton(
                                onPressed: _loading ? null : _login,
                                style: FilledButton.styleFrom(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  backgroundColor: AppColors.primary,
                                  disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.5),
                                  elevation: 0,
                                ).copyWith(
                                  shadowColor: WidgetStateProperty.all(AppColors.primary.withValues(alpha: 0.35)),
                                ),
                                child: _loading
                                    ? const SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                                      )
                                    : Text(
                                        AppLocalizations.of(context).signIn,
                                        style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.3),
                                      ),
                              ),
                            ),
                            if (_biometricAvailable) ...[
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  const Expanded(
                                    child: Divider(
                                      color: AppColors.outline,
                                      height: 1,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Text(
                                      l10n.or,
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.secondary,
                                      ),
                                    ),
                                  ),
                                  const Expanded(
                                    child: Divider(
                                      color: AppColors.outline,
                                      height: 1,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: OutlinedButton.icon(
                                  onPressed: _loading ? null : _biometricLogin,
                                  style: OutlinedButton.styleFrom(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    side: BorderSide(
                                      color: AppColors.primary
                                          .withValues(alpha: 0.4),
                                    ),
                                    foregroundColor: AppColors.primary,
                                  ),
                                  icon: Icon(
                                    _biometricKind == BiometricKind.face
                                        ? Icons.face_outlined
                                        : Icons.fingerprint,
                                    size: 20,
                                  ),
                                  label: Text(
                                    _biometricKind == BiometricKind.face
                                        ? l10n.biometricFaceId
                                        : l10n.biometricSignIn,
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],

                            const SizedBox(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.shield_outlined, size: 14, color: AppColors.secondary.withValues(alpha: 0.8)),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    AppLocalizations.of(context)
                                        .protectedByTwoFactor,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.secondary.withValues(alpha: 0.8),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
