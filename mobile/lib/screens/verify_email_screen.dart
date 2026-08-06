import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../l10n/generated/app_localizations.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/otp_code_field.dart';

class VerifyEmailScreen extends StatefulWidget {
  final String email;
  const VerifyEmailScreen({super.key, required this.email});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  String _code = '';
  bool _loading = false;
  bool _resent = false;
  String? _error;
  String? _success;

  Timer? _countdownTimer;
  int _resendSeconds = 0;

  @override
  void dispose() {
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

  Future<void> _verify(String code) async {
    final l10n = AppLocalizations.of(context);
    if (code.length != 6) {
      setState(() => _error = l10n.enter6DigitCode);
      return;
    }
    setState(() { _loading = true; _error = null; });
    final error = await context.read<ApiService>().verifyEmail(widget.email, code);
    if (!mounted) return;
    if (error == null) {
      setState(() { _loading = false; _success = l10n.emailVerifiedSuccess; });
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) Navigator.pop(context, true);
      });
    } else {
      setState(() { _error = error; _loading = false; });
    }
  }

  Future<void> _resend() async {
    if (_resendSeconds > 0) return;
    setState(() { _loading = true; _error = null; });
    await context.read<ApiService>().resendVerification(widget.email);
    if (!mounted) return;
    setState(() { _resent = true; _loading = false; });
    _startCountdown();
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      showBack: true,
      child: _success != null ? _successView() : _codeView(),
    );
  }

  Widget _codeView() {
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
          l10n.verificationCodeSent(widget.email),
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
              fontSize: 14, color: AppColors.secondary, height: 1.4),
        ),
        if (_resent) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.check_circle, size: 15, color: AppColors.success),
              const SizedBox(width: 5),
              Text(
                l10n.codeResent,
                style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.success,
                    fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ],
        const SizedBox(height: 28),
        OtpCodeField(
          autofocus: true,
          error: _error != null,
          onChanged: (value) => _code = value,
          onCompleted: _verify,
        ),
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
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            onPressed: _loading ? null : () => _verify(_code),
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
                    l10n.verifyEmail,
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
            onPressed: _loading || _resendSeconds > 0 ? null : _resend,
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
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.shield_outlined,
                size: 14, color: AppColors.secondary.withValues(alpha: 0.8)),
            const SizedBox(width: 6),
            Text(
              l10n.codeExpires30,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.secondary.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _successView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.check_circle_rounded, size: 72, color: AppColors.success),
        const SizedBox(height: 16),
        Text(
          AppLocalizations.of(context).emailVerified,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
              fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.4),
        ),
        const SizedBox(height: 8),
        Text(
          _success!,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(fontSize: 14, color: AppColors.secondary, height: 1.4),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Text(AppLocalizations.of(context).continueAction),
          ),
        ),
      ],
    );
  }
}