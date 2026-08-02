import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../services/cache_store.dart';
import '../services/push_service.dart';
import '../theme/app_theme.dart';
import 'verify_email_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;
  String _selectedLanguage = 'English';
  Map<String, dynamic>? _user;
  bool _loadingUser = true;

  final List<String> _languages = ['English', 'French', 'Spanish'];

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final user = await context.read<ApiService>().getUser();
    if (mounted) setState(() { _user = user; _loadingUser = false; });
  }

  Future<void> _verifyEmail() async {
    final email = _user?['email'] as String?;
    if (email == null) return;
    final api = context.read<ApiService>();
    await api.resendVerification(email);
    if (!mounted) return;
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
    final name = _user?['name'] as String? ?? 'SentryOps Administrator';
    final email = _user?['email'] as String? ?? 'admin@gmsoft.local';
    final emailVerified = _user?['email_verified_at'] != null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Settings'),
        automaticallyImplyLeading: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 8),

          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.outline.withValues(alpha: 0.45)),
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
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(Icons.person_outline, color: AppColors.primary, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 15)),
                      const SizedBox(height: 4),
                      Text(email, style: GoogleFonts.inter(color: AppColors.secondary, fontSize: 13)),
                      const SizedBox(height: 6),
                      if (emailVerified)
                        Row(
                          children: [
                            Icon(Icons.check_circle, size: 14, color: AppColors.success),
                            const SizedBox(width: 4),
                            Text('Verified', style: GoogleFonts.inter(fontSize: 12, color: AppColors.success)),
                          ],
                        )
                      else
                        Row(
                          children: [
                            Icon(Icons.warning_amber_rounded, size: 14, color: Colors.orange.shade700),
                            const SizedBox(width: 4),
                            Text('Not verified', style: GoogleFonts.inter(fontSize: 12, color: Colors.orange.shade700)),
                          ],
                        ),
                    ],
                  ),
                ),
                if (_loadingUser)
                  const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ),
          ),

          if (!emailVerified && _user != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton.icon(
                onPressed: _verifyEmail,
                icon: const Icon(Icons.mark_email_unread_outlined, size: 18),
                label: const Text('Verify Email Address'),
              ),
            ),
          ],

          const SizedBox(height: 28),

          Text('PREFERENCES', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.08, color: AppColors.primary)),
          const SizedBox(height: 12),

          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.outline.withValues(alpha: 0.35)),
              boxShadow: [
                BoxShadow(color: AppColors.outline.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 2), spreadRadius: -1),
              ],
            ),
            child: Column(
              children: [
                SwitchListTile(
                  title: Text('Push Alerts', style: GoogleFonts.inter(fontWeight: FontWeight.w500, fontSize: 15)),
                  subtitle: Text('Receive warnings for threshold breaches', style: GoogleFonts.inter(color: AppColors.secondary, fontSize: 13)),
                  value: _notificationsEnabled,
                  activeColor: AppColors.primary,
                  onChanged: (value) => setState(() => _notificationsEnabled = value),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
                Divider(height: 1, color: Colors.black.withValues(alpha: 0.05)),
                ListTile(
                  title: Text('Language', style: GoogleFonts.inter(fontWeight: FontWeight.w500, fontSize: 15)),
                  subtitle: Text(_selectedLanguage, style: GoogleFonts.inter(color: AppColors.secondary, fontSize: 13)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  trailing: DropdownButton<String>(
                    value: _selectedLanguage,
                    underline: const SizedBox(),
                    style: GoogleFonts.inter(fontSize: 14, color: AppColors.onSurface),
                    items: _languages.map((lang) => DropdownMenuItem(value: lang, child: Text(lang))).toList(),
                    onChanged: (lang) => setState(() => _selectedLanguage = lang ?? 'English'),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          Text('ACCOUNT', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.08, color: AppColors.primary)),
          const SizedBox(height: 12),

          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.outline.withValues(alpha: 0.35)),
              boxShadow: [
                BoxShadow(color: AppColors.outline.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 2), spreadRadius: -1),
              ],
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.lock_outline, color: AppColors.secondary, size: 22),
                  title: Text('Change Password', style: GoogleFonts.inter(fontWeight: FontWeight.w500, fontSize: 15)),
                  subtitle: Text('Update your account password', style: GoogleFonts.inter(color: AppColors.secondary, fontSize: 13)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.secondary, size: 22),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Use Forgot Password on the login screen.')),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          Text('COPILOT', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.08, color: AppColors.primary)),
          const SizedBox(height: 12),

          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.outline.withValues(alpha: 0.35)),
              boxShadow: [
                BoxShadow(color: AppColors.outline.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 2), spreadRadius: -1),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => Navigator.of(context).pop(),
                child: ListTile(
                  title: Text('AI Copilot Suite', style: GoogleFonts.inter(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 15)),
                  subtitle: Text('Predictive logs analysis & forecasts', style: GoogleFonts.inter(color: AppColors.secondary, fontSize: 13)),
                  leading: const Icon(Icons.auto_awesome, color: AppColors.primary, size: 24),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  trailing: const Icon(Icons.arrow_forward_outlined, color: AppColors.primary, size: 20),
                ),
              ),
            ),
          ),

          const SizedBox(height: 32),

          Container(
            decoration: BoxDecoration(
              color: AppColors.errorContainer.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.error.withValues(alpha: 0.18)),
              boxShadow: [
                BoxShadow(color: AppColors.error.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 3), spreadRadius: -1),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () async {
                  final api = context.read<ApiService>();
                  final navigator = Navigator.of(context);
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text('Sign Out', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
                      content: Text('Are you sure you want to end your SentryOps session?', style: GoogleFonts.inter(color: AppColors.secondary)),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                          child: const Text('Sign Out'),
                        ),
                      ],
                    ),
                  );

                  if (confirm == true) {
                    await PushService.unregisterToken(api);
                    await api.logout();
                    await CacheStore.clear();
                    navigator.pushReplacementNamed('/');
                  }
                },
                child: ListTile(
                  title: Text('Sign Out', style: GoogleFonts.inter(color: AppColors.error, fontWeight: FontWeight.w600, fontSize: 15)),
                  leading: const Icon(Icons.logout, color: AppColors.error, size: 24),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
