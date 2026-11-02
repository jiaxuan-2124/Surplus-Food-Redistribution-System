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

  // Same rule as the sign-up screen: 8+ chars, 1 uppercase, 1 symbol
  static final RegExp _passwordRegex =
      RegExp(r'^(?=.*[A-Z])(?=.*[!@#$%^&*(),.?":{}|<>]).{8,}$');

  final _tokenController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _isLoading = false;
  bool _codeVerified = false; // stage 2 when true
  bool _completed = false; // password was changed
  bool _obscureNew = true;
  bool _obscureConfirm = true;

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

    if (!_passwordRegex.hasMatch(newPassword)) {
      _showMessage(
          'Password must be at least 8 characters, with 1 uppercase letter and 1 symbol');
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

  Widget _requirementRow(String text, bool isMet) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        children: [
          Icon(
            isMet ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 14,
            color: isMet ? Colors.green : Colors.grey,
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              color: isMet ? Colors.green : Colors.grey,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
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
    final pw = _passwordController.text;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Center(
          child: Text(
            'Code verified. Choose your new password.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Colors.grey),
          ),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _passwordController,
          obscureText: _obscureNew,
          enableSuggestions: false,
          autocorrect: false,
          autofillHints: const [AutofillHints.newPassword],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'New Password',
            hintText: 'At least 8 chars, 1 uppercase, 1 symbol',
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              icon: Icon(
                  _obscureNew ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _obscureNew = !_obscureNew),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _requirementRow('At least 8 characters', pw.length >= 8),
        _requirementRow(
            'At least 1 uppercase letter (A-Z)', pw.contains(RegExp(r'[A-Z]'))),
        _requirementRow('At least 1 symbol (!@#\$%^&*)',
            pw.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))),
        const SizedBox(height: 16),
        TextField(
          controller: _confirmController,
          obscureText: _obscureConfirm,
          enableSuggestions: false,
          autocorrect: false,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Re-enter New Password',
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              icon: Icon(
                  _obscureConfirm ? Icons.visibility_off : Icons.visibility),
              onPressed: () =>
                  setState(() => _obscureConfirm = !_obscureConfirm),
            ),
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