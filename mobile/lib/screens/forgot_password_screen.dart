import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../l10n/generated/app_localizations.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/otp_code_field.dart';
import 'reset_password_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _email = TextEditingController();
  String _code = '';
  bool _loading = false;
  bool _sent = false;
  String? _error;

  Timer? _countdownTimer;
  int _resendSeconds = 0;

  @override
  void dispose() {
    _email.dispose();
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    _resendSeconds = 30;
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_resendSeconds <= 1) {
        _countdownTimer?.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _error = l10n.enterEmailAddress);
      return;
    }
    final emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!emailPattern.hasMatch(email)) {
      setState(() => _error = l10n.enterValidEmail);
      return;
    }
    setState(() { _loading = true; _error = null; });
    final result = await context.read<ApiService>().forgotPassword(email);
    if (!mounted) return;
    if (result['message'] != null) {
      setState(() { _sent = true; _loading = false; });
      _startCountdown();
    } else {
      setState(() {
        _error = result['message'] as String? ?? l10n.failedToSendReset;
        _loading = false;
      });
    }
  }

  Future<void> _resend() async {
    if (_resendSeconds > 0) return;
    await _send();
  }

  void _continue(String code) {
    if (code.isEmpty) {
      setState(() => _error = AppLocalizations.of(context).enterResetCode);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ResetPasswordScreen(
          email: _email.text.trim(),
          token: code,
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 20),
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
    return AuthScaffold(
      showBack: true,
      child: _sent ? _otpStep() : _emailStep(),
    );
  }

  Widget _emailStep() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.lock_reset, size: 44, color: AppColors.primary),
        const SizedBox(height: 20),
        Text(
          AppLocalizations.of(context).forgotPassword,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
              fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.4),
        ),
        const SizedBox(height: 8),
        Text(
          AppLocalizations.of(context).forgotPasswordSubtitle,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
              fontSize: 14, color: AppColors.secondary, height: 1.4),
        ),
        const SizedBox(height: 28),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          style: GoogleFonts.inter(fontSize: 14),
          decoration: _fieldDecoration(
            label: AppLocalizations.of(context).emailAddress,
            icon: Icons.email_outlined,
          ),
          onSubmitted: (_) => _loading ? null : _send(),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          _errorBanner(_error!),
        ],
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            onPressed: _loading ? null : _send,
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
                    AppLocalizations.of(context).sendResetCode,
                    style: GoogleFonts.inter(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
          ),
        ),
        const SizedBox(height: 20),
        _trustFooter(),
      ],
    );
  }

  Widget _otpStep() {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.mark_email_read_outlined, size: 44, color: AppColors.primary),
        const SizedBox(height: 20),
        Text(
          l10n.checkYourEmail,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
              fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.4),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.otpSentMessage(_email.text.trim()),
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
              fontSize: 14, color: AppColors.secondary, height: 1.4),
        ),
        const SizedBox(height: 28),
        OtpCodeField(
          autofocus: true,
          error: _error != null && _error!.contains('code'),
          onChanged: (value) => _code = value,
          onCompleted: _continue,
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          _errorBanner(_error!),
        ],
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            onPressed: _loading ? null : () => _continue(_code),
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              backgroundColor: AppColors.primary,
            ),
            child: Text(
              l10n.continueAction,
              style: GoogleFonts.inter(
                  fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton(
            onPressed:
                _loading || _resendSeconds > 0 ? null : _resend,
            style: OutlinedButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Text(
              _resendSeconds > 0
                  ? l10n.resendCodeCountdown(
                      _resendSeconds.toString().padLeft(2, '0'))
                  : l10n.resendCode,
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () {
            setState(() { _sent = false; _error = null; });
          },
          child: Text(
            l10n.changeEmail,
            style: GoogleFonts.inter(
                fontWeight: FontWeight.w600, color: AppColors.secondary),
          ),
        ),
        const SizedBox(height: 8),
        _trustFooter(),
      ],
    );
  }

  Widget _errorBanner(String message) {
    return Container(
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
              message,
              style: GoogleFonts.inter(
                  color: AppColors.error, fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _trustFooter() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.shield_outlined,
            size: 14, color: AppColors.secondary.withValues(alpha: 0.8)),
        const SizedBox(width: 6),
        Text(
          AppLocalizations.of(context).codeExpires30,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.secondary.withValues(alpha: 0.8),
          ),
        ),
      ],
    );
  }
}