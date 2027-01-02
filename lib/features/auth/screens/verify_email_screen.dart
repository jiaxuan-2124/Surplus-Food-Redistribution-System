import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../role/services/role_service.dart';
import '../services/auth_service.dart';
import '../utils/pending_verification.dart';
import 'login_screen.dart';

enum VerifyOrigin { signup, login, forgot }

class VerifyEmailScreen extends StatefulWidget {
  final String email;
  final Future<void> Function()? onVerified;
  final bool needDocs;
  final VerifyOrigin origin;

  const VerifyEmailScreen({
    super.key,
    required this.email,
    this.onVerified,
    this.needDocs = false,
    this.origin = VerifyOrigin.signup,
  });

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

  String? _hygieneName;
  Uint8List? _hygieneBytes;
  bool _hygieneError = false;
  String? _halalName;
  Uint8List? _halalBytes;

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

  Future<bool?> _confirmLeave() {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text(
          'Leave this page?',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Your account is created but not verified yet. '
          'You can verify later by signing in with your email and password.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay', style: TextStyle(color: _primary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Leave', style: TextStyle(color: Colors.red)),
          ),
        ],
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

  Future<void> _pickPdf({required bool hygiene}) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true,
    );
    if (result == null) return;
    setState(() {
      if (hygiene) {
        _hygieneName = result.files.single.name;
        _hygieneBytes = result.files.single.bytes;
        _hygieneError = false;
      } else {
        _halalName = result.files.single.name;
        _halalBytes = result.files.single.bytes;
      }
    });
  }

  Future<void> _submit() async {
    if (!_verified) {
      final token = _codeController.text.trim();
      if (token.length != 6) {
        _showMessage('Please enter the 6-digit code', error: true);
        return;
      }
      if (widget.needDocs && _hygieneBytes == null) {
        setState(() => _hygieneError = true);
        _showMessage('Please upload your Premises Hygiene Certificate.',
            error: true);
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

    try {
      if (widget.onVerified != null) {
        await widget.onVerified!();
      } else if (widget.needDocs && _hygieneBytes != null) {
        await _authService.uploadMerchantDocs(
          hygieneBytes: _hygieneBytes!,
          halalBytes: _halalBytes,
        );
      }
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

    await PendingVerification.clear();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);

    if (widget.origin == VerifyOrigin.login) {
      return;
    }

    if (widget.origin == VerifyOrigin.forgot) {
      try {
        await _authService.signOut();
      } catch (_) {}
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('Email verified! You can now reset your password.'),
            backgroundColor: _primary,
          ),
        );
      return;
    }

    messenger
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          content: Text('Email verified! Welcome to SecondPlate.'),
          backgroundColor: _primary,
        ),
      );
    await RoleService.navigateToRoleHome(context, openProfile: false);
  }

  Widget _pdfBox({
    required String? name,
    required VoidCallback onTap,
    bool hasError = false,
  }) {
    return InkWell(
      onTap: _verified ? null : onTap,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: hasError ? Colors.red : Colors.grey),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                name ?? 'Upload PDF file',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: name != null ? Colors.black : Colors.grey[600],
                ),
              ),
            ),
            const Icon(Icons.cloud_upload_outlined,
                size: 20, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canResend = _secondsLeft <= 0;

    return PopScope(
      canPop: _verified || widget.origin != VerifyOrigin.signup,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) {
          if (!_verified) PendingVerification.clear();
          return;
        }
        final leave = await _confirmLeave();
        if (leave != true || !mounted) return;
        await PendingVerification.clear();
        if (!mounted) return;
        Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF9F9F9),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          automaticallyImplyLeading: false,
          leading: _verified
              ? null
              : IconButton(
                  icon: const Icon(Icons.arrow_back, color: _primary),
                  onPressed: () => Navigator.maybePop(context),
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
                    labelText: 'Enter code',
                    border: OutlineInputBorder(),
                    counterText: '',
                  ),
                ),
                if (widget.needDocs) ...[
                  const SizedBox(height: 8),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Please upload your documents to finish your merchant registration.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Premises Hygiene Certificate *',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _pdfBox(
                    name: _hygieneName,
                    hasError: _hygieneError,
                    onTap: () => _pickPdf(hygiene: true),
                  ),
                  const SizedBox(height: 14),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'JAKIM Halal Cert (optional)',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _pdfBox(
                    name: _halalName,
                    onTap: () => _pickPdf(hygiene: false),
                  ),
                ],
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
                    padding: EdgeInsets.only(top: 8, bottom: 24),
                    child: Text(
                      'Wrong email? Go back and sign up again.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}