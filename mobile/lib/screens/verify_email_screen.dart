import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class VerifyEmailScreen extends StatefulWidget {
  final String email;
  const VerifyEmailScreen({super.key, required this.email});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _code = TextEditingController();
  bool _loading = false;
  bool _resent = false;
  String? _error;
  String? _success;

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Enter the 6-digit code from your email.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    final error = await context.read<ApiService>().verifyEmail(widget.email, code);
    if (!mounted) return;
    if (error == null) {
      setState(() { _loading = false; _success = 'Email verified successfully!'; _error = null; });
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) Navigator.pop(context, true);
      });
    } else {
      setState(() { _error = error; _loading = false; });
    }
  }

  Future<void> _resend() async {
    setState(() { _loading = true; _error = null; });
    await context.read<ApiService>().resendVerification(widget.email);
    if (!mounted) return;
    setState(() { _resent = true; _loading = false; });
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verify Email')),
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
                Icon(Icons.mark_email_read_outlined, size: 48, color: AppColors.primary),
                const SizedBox(height: 20),
                Text(
                  _success != null ? 'Verified!' : 'Check Your Email',
                  style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                if (_success == null)
                  Text(
                    'A verification code has been sent to ${widget.email}. Enter it below.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(fontSize: 14, color: AppColors.secondary, height: 1.4),
                  ),
                if (_resent)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Code resent!',
                      style: GoogleFonts.inter(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w600),
                    ),
                  ),
                const SizedBox(height: 24),
                if (_success == null) ...[
                  TextField(
                    controller: _code,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 8),
                    decoration: const InputDecoration(
                      labelText: 'Verification Code',
                      hintText: '000000',
                      prefixIcon: Icon(Icons.vpn_key_outlined),
                      counterText: '',
                    ),
                    onSubmitted: (_) => _verify(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: GoogleFonts.inter(color: AppColors.error, fontSize: 13)),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: _loading ? null : _verify,
                      child: _loading
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text('Verify Email'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton(
                      onPressed: _loading ? null : _resend,
                      child: const Text('Resend Code'),
                    ),
                  ),
                ] else ...[
                  Icon(Icons.check_circle, size: 64, color: AppColors.primary),
                  const SizedBox(height: 12),
                  Text(
                    _success!,
                    style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.primary),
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
