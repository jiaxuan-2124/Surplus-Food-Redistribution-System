import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/auth_service.dart';
import 'update_password_screen.dart';
import 'verify_email_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _sendResetCode() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      _showMessage('Please enter your email address');
      return;
    }

    setState(() => _isLoading = true);

    bool unverified = false;
    try {
      final result = await Supabase.instance.client
          .rpc('is_email_unverified', params: {'p_email': email});
      unverified = result == true;
    } catch (_) {}

    if (unverified) {
      try {
        await AuthService().resendSignupCode(email);
      } catch (_) {}
      if (!mounted) return;
      bool needDocs = false;
      try {
        final res = await Supabase.instance.client.rpc(
          'unverified_merchant_needs_docs',
          params: {'p_email': email},
        );
        needDocs = res == true;
      } catch (_) {}
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showMessage('This email is not verified yet. Please verify it first.');
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => VerifyEmailScreen(
            email: email,
            origin: VerifyOrigin.forgot,
            needDocs: needDocs,
          ),
        ),
      );
      return;
    }

    try {
      // Sends the "Reset Password" email template (must contain {{ .Token }}).
      await Supabase.instance.client.auth.resetPasswordForEmail(email);
    } on AuthException catch (e) {
      if (!mounted) return;
      final msg = e.message.toLowerCase();
      if (e.statusCode == '429' || msg.contains('rate limit')) {
        _showMessage('Please wait a minute before requesting another code.');
        setState(() => _isLoading = false);
        return;
      }
      // Any other auth error: stay generic so we don't reveal
      // whether this email has an account.
      debugPrint('Reset AuthException: ${e.statusCode} ${e.message}');
    } catch (e) {
      debugPrint('Reset error: $e');
      if (!mounted) return;
      _showMessage('Something went wrong. Please check your connection.');
      setState(() => _isLoading = false);
      return;
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    _showMessage("If an account exists for this email, we've sent a 6-digit code. Check your inbox and spam folder.");

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => UpdatePasswordScreen(userEmail: email),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot Password')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Enter your email address and we will send you a 6-digit code to reset your password.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email Address',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1B5E37),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _isLoading ? null : _sendResetCode,
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Send Reset Code'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}