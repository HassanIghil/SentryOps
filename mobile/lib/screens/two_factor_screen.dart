import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class TwoFactorScreen extends StatefulWidget {
  final String partialToken;
  const TwoFactorScreen({super.key, required this.partialToken});

  @override
  State<TwoFactorScreen> createState() => _TwoFactorScreenState();
}

class _TwoFactorScreenState extends State<TwoFactorScreen> {
  final _code = TextEditingController();
  final _recovery = TextEditingController();
  bool _loading = false;
  bool _useRecovery = false;
  String? _error;

  Future<void> _submitCode() async {
    final code = _code.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Enter the 6-digit code from your authenticator app.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    final result = await context.read<ApiService>().twoFactorChallenge(widget.partialToken, code);
    if (!mounted) return;
    if (result.success) {
      Navigator.pop(context, true);
    } else {
      setState(() { _error = result.error ?? 'Invalid code.'; _loading = false; });
    }
  }

  Future<void> _submitRecovery() async {
    final code = _recovery.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'Enter a recovery code.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    final result = await context.read<ApiService>().twoFactorRecovery(widget.partialToken, code);
    if (!mounted) return;
    if (result.success) {
      Navigator.pop(context, true);
    } else {
      setState(() { _error = result.error ?? 'Invalid recovery code.'; _loading = false; });
    }
  }

  @override
  void dispose() {
    _code.dispose();
    _recovery.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Two-Factor Authentication')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppColors.outline.withValues(alpha: 0.4)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.security, size: 48, color: AppColors.primary),
                const SizedBox(height: 20),
                Text(
                  _useRecovery ? 'Recovery Code' : 'Two-Factor Auth',
                  style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  _useRecovery
                      ? 'Enter one of your recovery codes to sign in.'
                      : 'Enter the 6-digit code from your authenticator app.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(fontSize: 14, color: AppColors.secondary, height: 1.4),
                ),
                const SizedBox(height: 24),
                if (!_useRecovery) ...[
                  TextField(
                    controller: _code,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: 8),
                    decoration: const InputDecoration(
                      counterText: '',
                      labelText: 'Authentication Code',
                      hintText: '000000',
                    ),
                    onSubmitted: (_) => _submitCode(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: GoogleFonts.inter(color: AppColors.error, fontSize: 13)),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: _loading ? null : _submitCode,
                      child: _loading
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text('Verify'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () {
                      setState(() { _useRecovery = true; _error = null; });
                    },
                    child: const Text('Use a Recovery Code'),
                  ),
                ] else ...[
                  TextField(
                    controller: _recovery,
                    decoration: const InputDecoration(
                      labelText: 'Recovery Code',
                      hintText: 'XXXXX-XXXXX',
                      prefixIcon: Icon(Icons.vpn_key_outlined),
                    ),
                    onSubmitted: (_) => _submitRecovery(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: GoogleFonts.inter(color: AppColors.error, fontSize: 13)),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: _loading ? null : _submitRecovery,
                      child: _loading
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text('Verify Recovery Code'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () {
                      setState(() { _useRecovery = false; _error = null; });
                    },
                    child: const Text('Use Authenticator Code'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
