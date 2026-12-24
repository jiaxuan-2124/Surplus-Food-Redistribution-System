import 'dart:async';

import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';

class VerifyEmailScreen extends StatefulWidget {
  final String email;
  final Future<void> Function()? onVerified;

  const VerifyEmailScreen({super.key, required this.email, this.onVerified});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  static const int _cooldownSeconds = 60;
  static const Color _primary = Color(0xFF1B5E37);

  final _authService = AuthService();
  final _codeController = TextEditingController();

  bool _isLoading = false;
  bool _verified = false;
  Timer? _timer;
  int _secondsLeft = _cooldownSeconds;

  @override
  void initState() {
    super.initState();
    _runTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  void _runTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsLeft <= 1) t.cancel();
      setState(() => _secondsLeft--);
    });
  }

  void _showMessage(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? Colors.red : null,
        ),
      );
  }

  Future<void> _resend() async {
    try {
      await _authService.resendSignupCode(widget.email);
      if (!mounted) return;
      _showMessage('A new code has been sent.');
      setState(() => _secondsLeft = _cooldownSeconds);
      _runTimer();
    } catch (e) {
      if (!mounted) return;
      final raw = e.toString().toLowerCase();
      if (raw.contains('rate limit') || raw.contains('429')) {
        _showMessage('Please wait a bit before requesting another code.',
            error: true);
      } else {
        _showMessage('Could not send the code. Check your connection.',
            error: true);
      }
    }
  }

  Future<void> _submit() async {
    if (!_verified) {
      final token = _codeController.text.trim();
      if (token.length != 6) {
        _showMessage('Please enter the 6-digit code', error: true);
        return;
      }

      setState(() => _isLoading = true);
      try {
        await _authService.verifySignupCode(
          email: widget.email,
          token: token,
        );
      } catch (_) {
        if (!mounted) return;
        _showMessage('Invalid or expired code. Please try again.',
            error: true);
        setState(() => _isLoading = false);
        return;
      }
      _verified = true;
    } else {
      setState(() => _isLoading = true);
    }

    if (widget.onVerified != null) {
      try {
        await widget.onVerified!();
      } catch (e) {
        debugPrint('After-verify step failed: $e');
        if (!mounted) return;
        _showMessage(
          'Email verified, but we could not upload your documents. Tap Try again.',
          error: true,
        );
        setState(() => _isLoading = false);
        return;
      }
    }

    try {
      await _authService.signOut();
    } catch (_) {}

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          content: Text('Email verified! Please log in.'),
          backgroundColor: _primary,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final canResend = _secondsLeft <= 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: _verified
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back, color: _primary),
                onPressed: () => Navigator.pop(context),
              ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const SizedBox(height: 24),
              const Icon(Icons.mark_email_read_outlined,
                  size: 56, color: _primary),
              const SizedBox(height: 16),
              const Text(
                'Verify your email',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Enter the 6-digit code sent to\n${widget.email}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Colors.grey),
              ),
              const SizedBox(height: 28),
              TextField(
                controller: _codeController,
                enabled: !_verified,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                autofillHints: const [AutofillHints.oneTimeCode],
                style: const TextStyle(fontSize: 22, letterSpacing: 8),
                decoration: const InputDecoration(
                  labelText: '6-Digit Code',
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _isLoading ? null : _submit,
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          _verified ? 'Try again' : 'Verify',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 8),
              if (!_verified)
                TextButton(
                  onPressed: canResend && !_isLoading ? _resend : null,
                  child: Text(
                    canResend
                        ? 'Resend code'
                        : 'Resend code in ${_secondsLeft}s',
                  ),
                ),
              if (!_verified)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Wrong email? Go back and sign up again.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}