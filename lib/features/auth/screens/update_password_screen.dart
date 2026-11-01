import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class UpdatePasswordScreen extends StatefulWidget {
  final String userEmail;

  const UpdatePasswordScreen({super.key, required this.userEmail});

  @override
  State<UpdatePasswordScreen> createState() => _UpdatePasswordScreenState();
}

class _UpdatePasswordScreenState extends State<UpdatePasswordScreen> {
  static const int _cooldownSeconds = 60;

  final _tokenController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _isLoading = false;
  bool _codeVerified = false; // stage 2 when true
  bool _completed = false; // password was changed

  Timer? _timer;
  int _secondsLeft = _cooldownSeconds; // a code was just sent

  @override
  void initState() {
    super.initState();
    _runTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _tokenController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    // If the user verified the code but leaves without finishing,
    // do not leave them logged in from the recovery session.
    if (_codeVerified && !_completed) {
      Supabase.instance.client.auth.signOut();
    }
    super.dispose();
  }

  void _runTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        t.cancel();
      }
      setState(() => _secondsLeft--);
    });
  }

  void _restartCooldown() {
    setState(() => _secondsLeft = _cooldownSeconds);
    _runTimer();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _resendCode() async {
    try {
      await Supabase.instance.client.auth
          .resetPasswordForEmail(widget.userEmail);
      if (!mounted) return;
      _showMessage('A new code has been sent if the account exists.');
      _restartCooldown();
    } on AuthException catch (e) {
      if (!mounted) return;
      final msg = e.message.toLowerCase();
      if (e.statusCode == '429' || msg.contains('rate limit')) {
        _showMessage('Please wait a bit before requesting another code.');
      } else {
        _showMessage('A new code has been sent if the account exists.');
        _restartCooldown();
      }
    } catch (_) {
      if (!mounted) return;
      _showMessage('Something went wrong. Please check your connection.');
    }
  }

  // Stage 1: check the 6-digit code.
  Future<void> _verifyCode() async {
    final token = _tokenController.text.trim();

    if (token.length != 6) {
      _showMessage('Please enter the valid 6-digit code');
      return;
    }

    setState(() => _isLoading = true);

    try {
      await Supabase.instance.client.auth.verifyOTP(
        email: widget.userEmail,
        token: token,
        type: OtpType.recovery,
      );
    } catch (_) {
      if (!mounted) return;
      _showMessage('Invalid or expired code. Please try again.');
      setState(() => _isLoading = false);
      return;
    }

    if (!mounted) return;
    _timer?.cancel();
    setState(() {
      _codeVerified = true;
      _isLoading = false;
    });
  }

  // Stage 2: set the new password.
  Future<void> _updatePassword() async {
    final newPassword = _passwordController.text; // do not trim passwords
    final confirm = _confirmController.text;

    if (newPassword.length < 6) {
      _showMessage('Password must be at least 6 characters');
      return;
    }

    if (newPassword != confirm) {
      _showMessage('Passwords do not match');
      return;
    }

    setState(() => _isLoading = true);
    final auth = Supabase.instance.client.auth;

    try {
      await auth.updateUser(UserAttributes(password: newPassword));
    } catch (_) {
      if (!mounted) return;
      _showMessage("Couldn't update your password. Try a different password.");
      setState(() => _isLoading = false);
      return;
    }

    _completed = true;

    // Sign out so the user logs in with the new password.
    try {
      await auth.signOut();
    } catch (_) {}

    if (!mounted) return;
    _showMessage('Password updated successfully! Please log in.');
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Widget _buildCodeStage() {
    final canResend = _secondsLeft <= 0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Enter the 6-digit code sent to\n${widget.userEmail}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: Colors.grey),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _tokenController,
          keyboardType: TextInputType.number,
          maxLength: 6,
          autofillHints: const [AutofillHints.oneTimeCode],
          decoration: const InputDecoration(
            labelText: '6-Digit Code',
            border: OutlineInputBorder(),
            counterText: '',
          ),
        ),
        const SizedBox(height: 24),
        _greenButton(label: 'Verify Code', onPressed: _verifyCode),
        const SizedBox(height: 12),
        TextButton(
          onPressed: canResend && !_isLoading ? _resendCode : null,
          child: Text(
            canResend ? 'Resend code' : 'Resend code in ${_secondsLeft}s',
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordStage() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Code verified. Choose your new password.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: Colors.grey),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _passwordController,
          obscureText: true,
          autofillHints: const [AutofillHints.newPassword],
          decoration: const InputDecoration(
            labelText: 'New Password',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _confirmController,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Re-enter New Password',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 24),
        _greenButton(label: 'Update Password', onPressed: _updatePassword),
      ],
    );
  }

  Widget _greenButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1B5E37),
          foregroundColor: Colors.white,
        ),
        onPressed: _isLoading ? null : onPressed,
        child: _isLoading
            ? const CircularProgressIndicator(color: Colors.white)
            : Text(label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Update Password')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: _codeVerified ? _buildPasswordStage() : _buildCodeStage(),
        ),
      ),
    );
  }
}