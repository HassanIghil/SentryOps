import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;
  String _selectedLanguage = 'English';

  final List<String> _languages = ['English', 'French', 'Spanish'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Console Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          // User Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
              boxShadow: ambientShadow,
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.person_outline, color: AppColors.primary, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SentryOps Administrator',
                        style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 15),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'admin@gmsoft.local',
                        style: GoogleFonts.inter(color: AppColors.secondary, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          Text(
            'GENERAL',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.08,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 10),

          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  title: Text('Push Alerts', style: GoogleFonts.inter(fontWeight: FontWeight.w500)),
                  subtitle: Text('Receive warnings for threshold breaches',
                      style: GoogleFonts.inter(color: AppColors.secondary, fontSize: 12)),
                  value: _notificationsEnabled,
                  activeColor: AppColors.primary,
                  onChanged: (value) {
                    setState(() => _notificationsEnabled = value);
                  },
                ),
                Divider(height: 1, color: Colors.black.withValues(alpha: 0.05)),
                ListTile(
                  title: Text('Console Language', style: GoogleFonts.inter(fontWeight: FontWeight.w500)),
                  subtitle: Text(_selectedLanguage, style: GoogleFonts.inter(color: AppColors.secondary, fontSize: 12)),
                  trailing: DropdownButton<String>(
                    value: _selectedLanguage,
                    underline: const SizedBox(),
                    style: GoogleFonts.inter(fontSize: 14, color: AppColors.onSurface),
                    items: _languages
                        .map((lang) => DropdownMenuItem(value: lang, child: Text(lang)))
                        .toList(),
                    onChanged: (lang) {
                      setState(() => _selectedLanguage = lang ?? 'English');
                    },
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),
          Text(
            'COPILOT',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.08,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 10),

          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
            ),
            child: ListTile(
              title: Text(
                'AI Copilot Suite',
                style: GoogleFonts.inter(color: AppColors.primary, fontWeight: FontWeight.w600),
              ),
              subtitle: Text('Predictive logs analysis & forecasts',
                  style: GoogleFonts.inter(color: AppColors.secondary, fontSize: 12)),
              leading: const Icon(Icons.auto_awesome, color: AppColors.primary),
              onTap: () {
                final appState = context.read<AppState>();
                appState.selectedTab = 2; // Switch shell tab to AI Insights
                Navigator.of(context).pop(); // Go back to Shell
              },
            ),
          ),

          const SizedBox(height: 24),

          // Logout
          Container(
            decoration: BoxDecoration(
              color: AppColors.errorContainer.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.error.withValues(alpha: 0.15)),
            ),
            child: ListTile(
              title: Text(
                'Sign Out',
                style: GoogleFonts.inter(color: AppColors.error, fontWeight: FontWeight.w600),
              ),
              leading: const Icon(Icons.logout, color: AppColors.error),
              onTap: () async {
                final api = context.read<ApiService>();
                final navigator = Navigator.of(context);
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Sign Out'),
                    content: const Text('Are you sure you want to end your SentryOps session?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                        child: const Text('Sign Out'),
                      ),
                    ],
                  ),
                );

                if (confirm == true) {
                  await api.logout();
                  navigator.pushReplacementNamed('/');
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}