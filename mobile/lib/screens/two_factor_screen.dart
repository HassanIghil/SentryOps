import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../l10n/generated/app_localizations.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/otp_code_field.dart';

class TwoFactorScreen extends StatefulWidget {
  final String partialToken;
  const TwoFactorScreen({super.key, required this.partialToken});

  @override
  State<TwoFactorScreen> createState() => _TwoFactorScreenState();
}

class _TwoFactorScreenState extends State<TwoFactorScreen> {
  final _recovery = TextEditingController();
  String _code = '';
  bool _loading = false;
  bool _useRecovery = false;
  String? _error;

  @override
  void dispose() {
    _recovery.dispose();
    super.dispose();
  }

  Future<void> _submitCode() async {
    final l10n = AppLocalizations.of(context);
    if (_code.length != 6) {
      setState(() => _error = l10n.enterAuthCode);
      return;
    }
    setState(() { _loading = true; _error = null; });
    final result = await context.read<ApiService>().twoFactorChallenge(widget.partialToken, _code);
    if (!mounted) return;
    if (result.success) {
      Navigator.pop(context, true);
    } else {
      setState(() { _error = result.error ?? l10n.invalidCode; _loading = false; });
    }
  }

  Future<void> _submitRecovery() async {
    final l10n = AppLocalizations.of(context);
    final code = _recovery.text.trim();
    if (code.isEmpty) {
      setState(() => _error = l10n.enterRecoveryCode);
      return;
    }
    setState(() { _loading = true; _error = null; });
    final result = await context.read<ApiService>().twoFactorRecovery(widget.partialToken, code);
    if (!mounted) return;
    if (result.success) {
      Navigator.pop(context, true);
    } else {
      setState(() { _error = result.error ?? l10n.invalidRecoveryCode; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      showBack: true,
      child: _useRecovery ? _recoveryView() : _codeView(),
    );
  }

  Widget _codeView() {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.security, size: 44, color: AppColors.primary),
        const SizedBox(height: 20),
        Text(
          l10n.twoFactorAuth,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
              fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.4),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.enterAuthCode,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
              fontSize: 14, color: AppColors.secondary, height: 1.4),
        ),
        const SizedBox(height: 28),
        OtpCodeField(
          autofocus: true,
          error: _error != null,
          onChanged: (value) => _code = value,
          onCompleted: (_) => _submitCode(),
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
            onPressed: _loading ? null : _submitCode,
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
                    l10n.verify,
                    style: GoogleFonts.inter(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
          ),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () {
            setState(() { _useRecovery = true; _error = null; });
          },
          child: Text(
            l10n.useRecoveryCode,
            style: GoogleFonts.inter(
                fontWeight: FontWeight.w600, color: AppColors.secondary),
          ),
        ),
      ],
    );
  }

  Widget _recoveryView() {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.vpn_key_outlined, size: 44, color: AppColors.primary),
        const SizedBox(height: 20),
        Text(
          l10n.recoveryCode,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
              fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.4),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.enterRecoveryCode,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
              fontSize: 14, color: AppColors.secondary, height: 1.4),
        ),
        const SizedBox(height: 28),
        TextField(
          controller: _recovery,
          autocorrect: false,
          style: GoogleFonts.inter(fontSize: 14),
          decoration: InputDecoration(
            labelText: l10n.recoveryCode,
            prefixIcon: const Icon(Icons.vpn_key_outlined, size: 20),
            hintText: l10n.recoveryCodeHint,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            filled: true,
            fillColor: AppColors.surfaceContainer,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide:
                  BorderSide(color: AppColors.outline.withValues(alpha: 0.35)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide:
                  BorderSide(color: AppColors.outline.withValues(alpha: 0.35)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                  color: AppColors.primary.withValues(alpha: 0.5), width: 1.5),
            ),
          ),
          onSubmitted: (_) => _submitRecovery(),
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
            onPressed: _loading ? null : _submitRecovery,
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
                    l10n.verifyRecoveryCode,
                    style: GoogleFonts.inter(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
          ),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () {
            setState(() { _useRecovery = false; _error = null; });
          },
          child: Text(
            l10n.useAuthenticatorCode,
            style: GoogleFonts.inter(
                fontWeight: FontWeight.w600, color: AppColors.secondary),
          ),
        ),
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
}