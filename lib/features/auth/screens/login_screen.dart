import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/auth_service.dart';
import '../services/login_lock_service.dart';
import 'register_screen.dart';
import 'verify_email_screen.dart';
import 'google_sign_in.dart';
import 'forgot_password_screen.dart';
import '../../role/services/role_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({Key? key}) : super(key: key);

  @override
  _LoginScreenState createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final AuthService _authService = AuthService();
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _navigated = false;

  StreamSubscription<AuthState>? _authSub;
  Timer? _lockTimer;
  int _lockSeconds = 0;

  static const _emailKey = 'remembered_email';

  Future<void> _loadSavedEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_emailKey);
      if (saved != null && saved.isNotEmpty && mounted) {
        setState(() {
          _identifierController.text = saved;
          _rememberMe = true;
        });
      }
    } catch (_) {}
  }

  Future<void> _saveEmailChoice(String email) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_rememberMe) {
        await prefs.setString(_emailKey, email);
      } else {
        await prefs.remove(_emailKey);
      }
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    _loadSavedEmail();
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) async {
      if (data.event == AuthChangeEvent.signedIn && mounted && !_navigated) {
        final user = data.session?.user;
        final hasRole = user?.userMetadata?['role'] != null;

        if (hasRole && await RoleService.isAccountDeactivated()) {
          final reason = await RoleService.getLatestSuspensionReason();
          await Supabase.instance.client.auth.signOut();
          if (!mounted) return;
          final message = (reason != null && reason.isNotEmpty)
              ? 'Account suspended: $reason. Please contact the administrator.'
              : 'This account has been suspended. Please contact the administrator.';
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Text(message),
                backgroundColor: Colors.red.shade700,
              ),
            );
          return;
        }

        if (!mounted || _navigated) return;

        if (!hasRole) {
          _navigated = true;
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const CompleteProfileScreen()),
            (route) => false,
          );
        } else {
          _navigated = true;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Login successful!'),
              backgroundColor: Color(0xFF1B5E37),
            ),
          );
          RoleService.navigateToRoleHome(context, openProfile: false);
        }
      }
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _lockTimer?.cancel();
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _startLock(int seconds) {
    _lockTimer?.cancel();
    setState(() => _lockSeconds = seconds);
    _lockTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_lockSeconds <= 1) {
        t.cancel();
        setState(() => _lockSeconds = 0);
      } else {
        setState(() => _lockSeconds--);
      }
    });
  }

  void _clearLockUi() {
    _lockTimer?.cancel();
    setState(() => _lockSeconds = 0);
  }

  String get _lockText {
    final m = _lockSeconds ~/ 60;
    final s = (_lockSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final identifier = _identifierController.text.trim();

      final lock = await LoginLockService.check(identifier);
      if (lock.locked) {
        if (mounted) _startLock(lock.secondsLeft);
        return;
      }

      await _authService.signIn(
        emailOrMatric: identifier,
        password: _passwordController.text.trim(),
      );
      LoginLockService.clear();

      await _saveEmailChoice(identifier);
      TextInput.finishAutofillContext();

    } catch (e) {
      if (!mounted) return;

      final rawError = e.toString().toLowerCase();
      if (rawError.contains('email not confirmed') ||
          rawError.contains('email_not_confirmed')) {
        final email =
            LoginLockService.toEmail(_identifierController.text.trim());
        try {
          await _authService.resendSignupCode(email);
        } catch (_) {}
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please verify your email first. We sent you a code.'),
            backgroundColor: Colors.red,
          ),
        );
        bool needDocs = false;
        try {
          final res = await Supabase.instance.client.rpc(
            'unverified_merchant_needs_docs',
            params: {'p_email': email},
          );
          needDocs = res == true;
        } catch (_) {}
        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VerifyEmailScreen(
              email: email,
              origin: VerifyOrigin.login,
              needDocs: needDocs,
            ),
          ),
        );
        return;
      }

      String errorMessage = 'Sign in failed. Please check your details.';
      if (e.toString().contains('Invalid login credentials') || e.toString().contains('400')) {
        errorMessage = 'Invalid email or password. Please try again.';
        final lock = await LoginLockService.recordFailure(
          _identifierController.text.trim(),
        );
        if (!mounted) return;
        if (lock.locked) {
          _startLock(lock.secondsLeft);
          return;
        }
        if (lock.attempts == 2) {
          errorMessage = 'Wrong password. 1 try left.';
        }
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _signInWithGoogle() async {
    try {
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: 'io.supabase.flutterquickstart://login-callback',
        queryParams: {'prompt': 'select_account'},
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Google Sign-In failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF1B5E37);

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: primaryColor),
          onPressed: () => Navigator.pop(context),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: AutofillGroup(
           child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: RichText(
                    text: const TextSpan(
                      text: 'Second',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF111111)),
                      children: [
                        TextSpan(
                          text: 'Plate',
                          style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 30),

                const Text(
                  'Welcome back',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF111111)),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Sign in to rescue surplus meals or manage your campus listings',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 30),

                const Text('Email', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _identifierController,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.username, AutofillHints.email],
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.person_outline, size: 18),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) {
                    if (_lockSeconds > 0) _clearLockUi();
                  },
                  validator: (v) => (v == null || v.isEmpty) ? 'Please enter your email' : null,
                ),
                const SizedBox(height: 16),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Password', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    GestureDetector(
                      onTap: () {
                        Navigator.push(context, MaterialPageRoute(builder: (context) => const ForgotPasswordScreen()));
                      },
                      child: const Text('Forgot Password?', style: TextStyle(fontSize: 12, color: primaryColor, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  validator: (v) => (v == null || v.length < 6) ? 'Password must be at least 6 characters' : null,
                ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    SizedBox(
                      height: 24,
                      width: 24,
                      child: Checkbox(
                        value: _rememberMe,
                        activeColor: primaryColor,
                        onChanged: (val) => setState(() => _rememberMe = val ?? true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text('Remember my email', style: TextStyle(fontSize: 12, color: Colors.black87)),
                  ],
                ),
                const SizedBox(height: 24),

                if (_lockSeconds > 0) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.lock_outline, size: 18, color: Colors.red.shade700),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Too many tries. Try again in $_lockText',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const ForgotPasswordScreen()),
                            );
                          },
                          child: const Text(
                            'Forgot Password?',
                            style: TextStyle(
                              fontSize: 13,
                              color: primaryColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                    ),
                    onPressed: (_isLoading || _lockSeconds > 0) ? null : _login,
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('Sign In', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
                  ),
                ),
                const SizedBox(height: 20),

                Row(
                  children: const [
                    Expanded(child: Divider()),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.0),
                      child: Text('or', style: TextStyle(color: Colors.grey, fontSize: 12)),
                    ),
                    Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 20),

                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: _signInWithGoogle,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Image(
                        image: AssetImage('assets/google_logo.png'),
                        width: 20,
                        height: 20,
                      ),
                      SizedBox(width: 10),
                      Text('Continue with Google', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text("Don't have an account? ", style: TextStyle(fontSize: 12)),
                    GestureDetector(
                      onTap: () {
                        Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const RegisterScreen()));
                      },
                      child: const Text('Register Now', style: TextStyle(fontSize: 12, color: primaryColor, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ],
            ),
           ),
          ),
        ),
      ),
    );
  }
}