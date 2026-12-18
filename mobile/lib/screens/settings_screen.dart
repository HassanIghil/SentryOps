import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../l10n/generated/app_localizations.dart';
import '../providers/locale_provider.dart';
import '../services/api_service.dart';
import '../services/biometric_service.dart';
import '../services/cache_store.dart';
import '../services/push_service.dart';
import '../theme/app_theme.dart';
import 'verify_email_screen.dart';
import 'change_password_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
  bool _notificationsEnabled = true;
  bool _biometricEnabled = false;
  bool _biometricLoading = false;
  Map<String, dynamic>? _user;
  bool _loadingUser = true;
  late final AnimationController _animController;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );
    _animController.forward();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final api = context.read<ApiService>();
    final user = await api.getUser();
    if (!mounted) return;
    final serverPref = user?['push_alerts_enabled'] as bool?;
    if (serverPref != null) {
      _notificationsEnabled = serverPref;
    } else {
      _notificationsEnabled = await PushService.alertsEnabled();
    }
    _biometricEnabled = await BiometricService.enabled;
    if (mounted) {
      setState(() { _user = user; _loadingUser = false; });
    }
  }

  Future<void> _handlePushToggle(bool enabled) async {
    if (!mounted) return;
    setState(() => _notificationsEnabled = enabled);
    await PushService.setAlertsEnabled(enabled);
    if (!mounted) return;
    final api = context.read<ApiService>();
    await api.setPushAlertsEnabled(enabled);
    if (enabled) {
      await PushService.registerToken(api);
    } else {
      await PushService.unregisterToken(api);
    }
  }

  Future<void> _handleBiometricToggle(bool enabled) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    if (enabled) {
      if (!await BiometricService.hasEnrolledBiometrics()) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.biometricUnavailable,
              style: GoogleFonts.inter(fontSize: 14),
            ),
          ),
        );
        return;
      }
      final email = _user?['email'] as String?;
      if (email == null) return;
      final password = await _confirmPasswordDialog(email);
      if (password == null || !mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      setState(() => _biometricLoading = true);
      final ok = await BiometricService.authenticate(
        reason: l10n.biometricAuthReason,
      );
      if (!mounted) return;
      if (ok) {
        await BiometricService.saveCredentials(email, password);
        await BiometricService.setEnabled(true);
        if (!mounted) return;
        setState(() { _biometricEnabled = true; _biometricLoading = false; });
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.biometricEnabledSnack)),
        );
      } else {
        setState(() => _biometricLoading = false);
      }
    } else {
      await BiometricService.disable();
      await BiometricService.clearCredentials();
      if (!mounted) return;
      setState(() => _biometricEnabled = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.biometricDisabledSnack)),
      );
    }
  }

  Future<String?> _confirmPasswordDialog(String email) async {
    final messenger = ScaffoldMessenger.of(context);
    final api = context.read<ApiService>();
    final result = await showDialog<String>(
      context: context,
      builder: (_) => const _ConfirmPasswordDialog(),
    );
    if (result == null || result.isEmpty) return null;
    final ok = await api.login(email, result);
    if (ok.success) return result;
    if (!mounted) return null;
    messenger.showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).wrongPassword)),
    );
    return null;
  }

  Future<void> _verifyEmail() async {
    if (!mounted) return;
    final email = _user?['email'] as String?;
    if (email == null) return;
    final api = context.read<ApiService>();
    await api.resendVerification(email);
    if (!mounted) return;
    final verified = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => VerifyEmailScreen(email: email)));
    if (verified == true && mounted) {
      _loadUser();
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.inter(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.08,
        color: AppColors.primary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final localeProvider = context.watch<LocaleProvider>();
    final name = _user?['name'] as String? ?? 'SentryOps Administrator';
    final email = _user?['email'] as String? ?? 'admin@gmsoft.local';
    final emailVerified = _user?['email_verified_at'] != null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(l10n.settingsTitle),
        automaticallyImplyLeading: true,
      ),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 48),
          children: [
            const SizedBox(height: 8),

            _profileCard(context, name, email, emailVerified),

            if (!emailVerified && _user != null) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: _verifyEmail,
                  icon: const Icon(Icons.mark_email_unread_outlined, size: 18),
                  label: Text(l10n.verifyEmailAddress),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    side: BorderSide(
                      color: AppColors.primary.withValues(alpha: 0.35),
                    ),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 28),
            _sectionLabel(l10n.preferences),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.outline.withValues(alpha: 0.35),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.outline.withValues(alpha: 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                    spreadRadius: -1,
                  ),
                ],
              ),
              child: Column(
                children: [
SwitchListTile(
                     title: Text(
                       l10n.pushAlerts,
                       style: GoogleFonts.inter(
                         fontWeight: FontWeight.w500,
                         fontSize: 15,
                       ),
                     ),
                     subtitle: Text(
                       l10n.pushAlertsSubtitle,
                       style: GoogleFonts.inter(
                         color: AppColors.secondary,
                         fontSize: 13,
                       ),
                     ),
                     value: _notificationsEnabled,
                     activeColor: AppColors.primary,
onChanged: PushService.isSupported
                    ? (value) => _handlePushToggle(value)
                    : null,
                     contentPadding: const EdgeInsets.symmetric(
                         horizontal: 16, vertical: 8),
                   ),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: Colors.black.withValues(alpha: 0.05),
                  ),
                  SwitchListTile(
                    title: Text(
                      l10n.fingerprintSignIn,
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w500,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: Text(
                      l10n.fingerprintSignInSubtitle,
                      style: GoogleFonts.inter(
                        color: AppColors.secondary,
                        fontSize: 13,
                      ),
                    ),
                    secondary: _biometricLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            Icons.fingerprint,
                            color: AppColors.secondary,
                            size: 22,
                          ),
                    value: _biometricEnabled,
                    activeColor: AppColors.primary,
                    onChanged: _biometricLoading
                        ? null
                        : (value) => _handleBiometricToggle(value),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: Colors.black.withValues(alpha: 0.05),
                  ),
                  ListTile(
                    title: Text(
                      l10n.language,
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w500,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: Text(
                      localeProvider.isUsingSystemLocale
                          ? l10n.systemLanguage
                          : localeProvider.locale.languageCode == 'fr'
                              ? l10n.languageFrench
                              : l10n.languageEnglish,
                      style: GoogleFonts.inter(
                        color: AppColors.secondary,
                        fontSize: 13,
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    trailing: DropdownButton<String>(
                      value: localeProvider.isUsingSystemLocale
                          ? 'system'
                          : localeProvider.locale.languageCode,
                      underline: const SizedBox(),
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: AppColors.onSurface,
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'system',
                          child: Text(l10n.systemLanguage),
                        ),
                        DropdownMenuItem(
                          value: 'en',
                          child: Text(l10n.languageEnglish),
                        ),
                        DropdownMenuItem(
                          value: 'fr',
                          child: Text(l10n.languageFrench),
                        ),
                      ],
                      onChanged: (lang) async {
                        switch (lang) {
                          case 'en':
                            await localeProvider.setLocale(const Locale('en'));
                          case 'fr':
                            await localeProvider.setLocale(const Locale('fr'));
                          default:
                            await localeProvider.resetToSystemLocale();
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),
            _sectionLabel(l10n.account),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.outline.withValues(alpha: 0.35),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.outline.withValues(alpha: 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                    spreadRadius: -1,
                  ),
                ],
              ),
              child: ListTile(
                leading: const Icon(
                  Icons.lock_outline,
                  color: AppColors.secondary,
                  size: 22,
                ),
                title: Text(
                  l10n.changePassword,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w500,
                    fontSize: 15,
                  ),
                ),
                subtitle: Text(
                  l10n.changePasswordSubtitle,
                  style: GoogleFonts.inter(
                    color: AppColors.secondary,
                    fontSize: 13,
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 8),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: AppColors.secondary,
                  size: 22,
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const ChangePasswordScreen(),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 28),
            _sectionLabel(l10n.copilot),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.outline.withValues(alpha: 0.35),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.outline.withValues(alpha: 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                    spreadRadius: -1,
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => Navigator.of(context).pop(),
                  child: ListTile(
                    title: Text(
                      l10n.aiCopilotSuite,
                      style: GoogleFonts.inter(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: Text(
                      l10n.copilotSubtitle,
                      style: GoogleFonts.inter(
                        color: AppColors.secondary,
                        fontSize: 13,
                      ),
                    ),
                    leading: const Icon(
                      Icons.auto_awesome,
                      color: AppColors.primary,
                      size: 24,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    trailing: const Icon(
                      Icons.arrow_forward_outlined,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 32),

            Container(
              decoration: BoxDecoration(
                color: AppColors.errorContainer.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.18),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.error.withValues(alpha: 0.08),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                    spreadRadius: -1,
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _signOut,
                  child: ListTile(
                    title: Text(
                      l10n.signOut,
                      style: GoogleFonts.inter(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    leading: const Icon(
                      Icons.logout,
                      color: AppColors.error,
                      size: 24,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 48),
            Center(
              child: Text(
                l10n.versionLabel,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.secondary.withValues(alpha: 0.7),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileCard(BuildContext context, String name, String email, bool emailVerified) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.outline.withValues(alpha: 0.45),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.outline.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 4),
            spreadRadius: -2,
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primary, AppColors.tertiary],
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.2),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.person_outline,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  style: GoogleFonts.inter(
                    color: AppColors.secondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                if (emailVerified)
                  Row(
                    children: [
                      Icon(
                        Icons.check_circle,
                        size: 14,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l10n.verified,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.success,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 14,
                        color: Colors.orange.shade700,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l10n.notVerified,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: Colors.orange.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          if (_loadingUser)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
    );
  }

  Future<void> _signOut() async {
    final api = context.read<ApiService>();
    final navigator = Navigator.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final l10n = AppLocalizations.of(ctx);
        return AlertDialog(
          title: Text(
            l10n.signOut,
            style: GoogleFonts.inter(fontWeight: FontWeight.w700),
          ),
          content: Text(
            l10n.signOutConfirm,
            style: GoogleFonts.inter(color: AppColors.secondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
              ),
              child: Text(l10n.signOut),
            ),
          ],
        );
      },
    );

    if (confirm == true) {
      await PushService.unregisterToken(api);
      await api.logout();
      await CacheStore.clear();
      navigator.pushReplacementNamed('/');
    }
  }
}

/// Biometric-confirm password dialog.
///
/// Owns its [TextEditingController] and disposes it in [State.dispose],
/// which runs only after the dialog's exit animation has unmounted the
/// subtree. Disposing right after `showDialog` resolves crashes with
/// "used after being disposed" because the TextField is still being
/// rebuilt during the exit animation.
class _ConfirmPasswordDialog extends StatefulWidget {
  const _ConfirmPasswordDialog();

  @override
  State<_ConfirmPasswordDialog> createState() => _ConfirmPasswordDialogState();
}

class _ConfirmPasswordDialogState extends State<_ConfirmPasswordDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(
        l10n.enableBiometricConfirmTitle,
        style: GoogleFonts.inter(fontWeight: FontWeight.w700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.enableBiometricConfirmSubtitle,
            style: GoogleFonts.inter(
              color: AppColors.secondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            obscureText: true,
            autofocus: true,
            decoration: InputDecoration(
              labelText: l10n.confirmPassword,
              prefixIcon: const Icon(Icons.lock_outline, size: 20),
              filled: true,
              fillColor: AppColors.surfaceContainer,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: AppColors.outline.withValues(alpha: 0.35),
                ),
              ),
            ),
            onSubmitted: (v) => Navigator.pop(context, v),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(l10n.confirm),
        ),
      ],
    );
  }
}
