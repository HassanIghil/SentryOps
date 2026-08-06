import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../l10n/generated/app_localizations.dart';
import '../services/api_service.dart';
import '../services/biometric_service.dart';
import '../theme/app_theme.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  bool _done = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _newPassword.dispose();
    _confirm.dispose();
    super.dispose();
  }

  int get _strength {
    final p = _newPassword.text;
    if (p.length < 8) return 0;
    var score = 1;
    if (p.length >= 12) score++;
    if (RegExp(r'[A-Z]').hasMatch(p) && RegExp(r'[a-z]').hasMatch(p)) score++;
    if (RegExp(r'\d').hasMatch(p)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) score++;
    return score.clamp(1, 4);
  }

  String get _strengthLabel => switch (_strength) {
        1 => AppLocalizations.of(context).strengthWeak,
        2 => AppLocalizations.of(context).strengthFair,
        3 => AppLocalizations.of(context).strengthGood,
        _ => AppLocalizations.of(context).strengthStrong,
      };

  Color get _strengthColor => switch (_strength) {
        1 => AppColors.error,
        2 => Colors.orange.shade700,
        3 => AppColors.tertiary,
        _ => AppColors.success,
      };

  bool get _matches =>
      _confirm.text.isNotEmpty && _newPassword.text == _confirm.text;

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (_current.text.isEmpty) {
      setState(() => _error = l10n.enterCurrentPassword);
      return;
    }
    if (_newPassword.text.length < 8) {
      setState(() => _error = l10n.newPasswordMin8);
      return;
    }
    if (!_matches) {
      setState(() => _error = l10n.passwordsDoNotMatch);
      return;
    }
    setState(() { _loading = true; _error = null; });
    final err = await context.read<ApiService>().changePassword(
      _current.text,
      _newPassword.text,
    );
    if (!mounted) return;
    if (err == null) {
      final creds = await BiometricService.readCredentials();
      if (creds != null) {
        await BiometricService.saveCredentials(creds.email, _newPassword.text);
      }
      if (!mounted) return;
      setState(() => _done = true);
    } else {
      setState(() { _error = err; _loading = false; });
    }
  }

  InputDecoration _fieldDecoration({
    required String label,
    required IconData icon,
    required bool obscure,
    required VoidCallback onToggle,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 20),
      suffixIcon: IconButton(
        tooltip: obscure ? 'Show password' : 'Hide password',
        icon: Icon(
          obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          size: 20,
          color: AppColors.secondary,
        ),
        onPressed: onToggle,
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
        borderSide:
            BorderSide(color: AppColors.primary.withValues(alpha: 0.5), width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          AppLocalizations.of(context).changePassword,
          style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 18),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppColors.outline.withValues(alpha: 0.4)),
            ),
            child: _done ? _successView() : _formView(),
          ),
        ),
      ),
    );
  }

  Widget _successView() {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.check_circle_rounded, size: 72, color: AppColors.success),
        const SizedBox(height: 16),
        Text(
          l10n.changePasswordTitle,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
              fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.changePasswordSubtitle,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
              fontSize: 14, color: AppColors.secondary, height: 1.4),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              backgroundColor: AppColors.primary,
            ),
            child: Text(
              l10n.done,
              style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }

  Widget _formView() {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.lock_reset, size: 44, color: AppColors.primary),
        const SizedBox(height: 20),
        Text(
          l10n.changePassword,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
              fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.4),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.changePasswordHint,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
              fontSize: 14, color: AppColors.secondary, height: 1.4),
        ),
        const SizedBox(height: 28),
        TextField(
          controller: _current,
          obscureText: _obscureCurrent,
          style: GoogleFonts.inter(fontSize: 14),
          decoration: _fieldDecoration(
            label: l10n.currentPassword,
            icon: Icons.lock_outlined,
            obscure: _obscureCurrent,
            onToggle: () => setState(() => _obscureCurrent = !_obscureCurrent),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _newPassword,
          obscureText: _obscureNew,
          style: GoogleFonts.inter(fontSize: 14),
          decoration: _fieldDecoration(
            label: l10n.newPassword,
            icon: Icons.lock_reset,
            obscure: _obscureNew,
            onToggle: () => setState(() => _obscureNew = !_obscureNew),
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (_newPassword.text.isNotEmpty) ...[
          const SizedBox(height: 10),
          _strengthMeter(),
        ],
        const SizedBox(height: 16),
        TextField(
          controller: _confirm,
          obscureText: _obscureConfirm,
          style: GoogleFonts.inter(fontSize: 14),
          decoration: _fieldDecoration(
            label: l10n.confirmPassword,
            icon: Icons.lock_outline,
            obscure: _obscureConfirm,
            onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submit(),
        ),
        if (_confirm.text.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                _matches ? Icons.check_circle : Icons.error_outline,
                size: 15,
                color: _matches ? AppColors.success : AppColors.error,
              ),
              const SizedBox(width: 6),
              Text(
                _matches ? l10n.passwordsMatch : l10n.passwordsDoNotMatch,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: _matches ? AppColors.success : AppColors.error,
                ),
              ),
            ],
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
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
                    style: GoogleFonts.inter(
                        color: AppColors.error,
                        fontSize: 13,
                        fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            onPressed: _loading ? null : _submit,
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              backgroundColor: AppColors.primary,
            ),
            child: _loading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2.5),
                  )
                : Text(
                    l10n.updatePassword,
                    style: GoogleFonts.inter(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _strengthMeter() {
    final strength = _strength;
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: strength / 4,
              minHeight: 5,
              backgroundColor: AppColors.surfaceContainerHigh,
              valueColor: AlwaysStoppedAnimation(_strengthColor),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          _strengthLabel,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: _strengthColor,
          ),
        ),
      ],
    );
  }
}