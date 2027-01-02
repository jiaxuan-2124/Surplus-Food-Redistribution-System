import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'features/auth/screens/welcome_screen.dart';
import 'features/auth/screens/google_sign_in.dart'; // CompleteProfileScreen
import 'features/role/services/role_service.dart';

import 'features/food_listing/screens/customer_home_screen.dart';
import 'features/food_listing/screens/merchant_dashboard_screen.dart';
import 'features/food_listing/screens/admin_listing_moderation_screen.dart';
import 'features/pickup_qr/services/pickup_reminder_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase using values from supabase_config.json
  await Supabase.initialize(
    url: const String.fromEnvironment('SUPABASE_URL'),
    anonKey: const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
  );

  debugPrint('Supabase initialized successfully.');
  await PickupReminderService.init();
  runApp(const SurplusFoodApp());
}

class SurplusFoodApp extends StatefulWidget {
  const SurplusFoodApp({super.key});

  @override
  State<SurplusFoodApp> createState() => _SurplusFoodAppState();
}

class _SurplusFoodAppState extends State<SurplusFoodApp> {
  // Global Navigator Key allows pushing screens from inside the auth listener
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();

    // LISTEN FOR SUPABASE AUTH EVENTS (Social Auth only)
    Supabase.instance.client.auth.onAuthStateChange.listen((data) async {
      final event = data.event;
      final session = data.session;

      // OAuth Event (Triggered when returning from Google/Facebook login)
      if (event == AuthChangeEvent.signedIn && session != null) {
        final userId = session.user.id;

        // Check if user profile already has a role defined
        final response = await Supabase.instance.client
            .from('profiles')
            .select('role')
            .eq('id', userId)
            .maybeSingle();

        // Route new users without a role to role selection, or existing users to home
        if (response == null || response['role'] == null) {
          // TODO: Replace with your Role Selection screen route
          // _navigatorKey.currentState?.pushReplacementNamed('/role-selection');
        } else {
          // TODO: Replace with your Student/Merchant Dashboard routes
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey, // Attached global key here
      title: 'SecondPlate',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1B5E37),
        useMaterial3: true,
      ),
      // CHANGED: decide the first screen from the saved login
      home: const StartupGate(),
      // ADDED: named routes so any screen can open the food listing screens
      routes: {
        '/customer-home': (_) => const CustomerHomeScreen(),
        '/merchant-dashboard': (_) => const MerchantDashboardScreen(),
        '/admin-listings': (_) => const AdminListingModerationScreen(),
      },
    );
  }
}

/// Runs once when the app opens and decides where to go:
///  1. no saved login                      -> Welcome page
///  2. user deleted in Supabase            -> sign out, Welcome page
///  3. account suspended / profile missing -> sign out, Welcome + message
///  4. everything fine                     -> the user's home screen
/// If the phone is offline, the saved login is trusted so the app still opens.
class StartupGate extends StatefulWidget {
  const StartupGate({super.key});

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate>
    with SingleTickerProviderStateMixin {
  static const _brandGreen = Color(0xFF1B5E37);
  static const _cream = Color(0xFFFDFBEF);

  bool _showWelcome = false;
  late final AnimationController _splashCtrl;
  late final Animation<double> _blobExpand;
  late final Animation<double> _welcomeFade;
  late final Animation<double> _waveWipe;

  @override
  void initState() {
    super.initState();
    _splashCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );

    // 0.50s -> 1.45s: cream heart-shield expands smoothly to fill the screen
    _blobExpand = CurvedAnimation(
      parent: _splashCtrl,
      curve: const Interval(0.16, 0.45, curve: Curves.easeInOutCubic),
    );

    // 1.35s -> 2.00s: "WELCOME" fades in cleanly
    _welcomeFade = CurvedAnimation(
      parent: _splashCtrl,
      curve: const Interval(0.42, 0.62, curve: Curves.easeOut),
    );

    // 2.45s -> 3.20s: smooth curved white wave sweeps down from top
    _waveWipe = CurvedAnimation(
      parent: _splashCtrl,
      curve: const Interval(0.76, 1.0, curve: Curves.easeInOutCubic),
    );

    _splashCtrl.forward();
    _check();
  }

  @override
  void dispose() {
    _splashCtrl.dispose();
    super.dispose();
  }

  void _goWelcome({String? message}) {
    if (!mounted) return;
    setState(() => _showWelcome = true);
    if (message != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: Colors.red.shade700,
            ),
          );
      });
    }
  }

  Future<void> _check() async {
    final minSplash = Future.delayed(const Duration(milliseconds: 3250));
    final auth = Supabase.instance.client.auth;

    // 1. No saved login
    if (auth.currentSession == null) {
      await minSplash;
      _goWelcome();
      return;
    }

    // 2. Does the user still exist in Supabase?
    try {
      await auth.getUser();
    } on AuthRetryableFetchException {
      // Offline: trust the saved login and carry on.
    } on AuthException {
      await auth.signOut();
      await minSplash;
      _goWelcome();
      return;
    } catch (_) {
      // Any other network problem: carry on.
    }

    final user = auth.currentUser;
    if (user == null) {
      await minSplash;
      _goWelcome();
      return;
    }

    // Social login users who have not finished their profile yet
    final hasRole = user.userMetadata?['role'] != null;
    if (!hasRole) {
      await minSplash;
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const CompleteProfileScreen()),
        (route) => false,
      );
      return;
    }

    // 3. Suspended (or profile missing)?
    try {
      if (await RoleService.isAccountDeactivated()) {
        final reason = await RoleService.getLatestSuspensionReason();
        await auth.signOut();
        await minSplash;
        _goWelcome(
          message: (reason != null && reason.isNotEmpty)
              ? 'Account suspended: $reason. Please contact the administrator.'
              : 'This account has been suspended. Please contact the administrator.',
        );
        return;
      }
    } catch (_) {
      // Could not check (offline): carry on.
    }

    // 4. All good: go to the user's home screen
    await minSplash;
    if (!mounted) return;
    RoleService.navigateToRoleHome(context, openProfile: false);
  }

  @override
  Widget build(BuildContext context) {
    if (_showWelcome) return const WelcomeScreen();
    // Video-matched splash: solid SecondPlate green (#1B5E37), expanding cream
    // heart-shield revealing the logo, "WELCOME" fade-in, and downward wave wipe.
    return Scaffold(
      backgroundColor: _brandGreen,
      body: AnimatedBuilder(
        animation: _splashCtrl,
        builder: (context, _) {
          return Stack(
            fit: StackFit.expand,
            children: [
              // 1. Expanding cream heart-shield shape over solid #1B5E37 green
              CustomPaint(
                painter: _HeartBlobRevealPainter(
                  progress: _blobExpand.value,
                  color: _cream,
                ),
              ),

              // 2. Centered SecondPlate logo + title + tagline + WELCOME
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/logo.png',
                        width: 175,
                        height: 175,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(height: 14),
                      RichText(
                        text: const TextSpan(
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                          ),
                          children: [
                            TextSpan(
                              text: 'Second',
                              style: TextStyle(color: Color(0xFF144D29)),
                            ),
                            TextSpan(
                              text: 'Plate',
                              style: TextStyle(color: Color(0xFF64A338)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Give Food a Second Chance.',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF1B432C),
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 44),
                      Opacity(
                        opacity: _welcomeFade.value,
                        child: const Text(
                          'WELCOME',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: _brandGreen,
                            letterSpacing: 2.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 3. Smooth downward curved white wave wipe-out at the end
              if (_waveWipe.value > 0)
                CustomPaint(
                  painter: _TopWaveWipePainter(
                    progress: _waveWipe.value,
                    color: Colors.white,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Paints the organic cream heart-shield shape that starts framing the logo
/// and smoothly scales up to fill the entire screen.
class _HeartBlobRevealPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _HeartBlobRevealPainter({
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    if (progress >= 0.995) {
      canvas.drawRect(Offset.zero & size, paint);
      return;
    }

    // Scale from 1.0 (framing the logo) up to 3.4 (filling the full screen)
    final scale = 1.0 + (progress * 2.4);
    final cx = size.width * 0.5;
    final cy = size.height * 0.48;
    final w = size.width * 0.42 * scale;
    final h = size.height * 0.27 * scale;

    final path = Path()
      ..moveTo(cx, cy - h * 0.82)
      // Right upper lobe
      ..cubicTo(
        cx + w * 0.36, cy - h * 1.12,
        cx + w * 1.05, cy - h * 0.95,
        cx + w * 0.98, cy - h * 0.18,
      )
      // Right lower curve down to soft pointed bottom
      ..cubicTo(
        cx + w * 0.92, cy + h * 0.50,
        cx + w * 0.32, cy + h * 0.88,
        cx, cy + h * 1.08,
      )
      // Left lower curve back up
      ..cubicTo(
        cx - w * 0.32, cy + h * 0.88,
        cx - w * 0.92, cy + h * 0.50,
        cx - w * 0.98, cy - h * 0.18,
      )
      // Left upper lobe back to top dip
      ..cubicTo(
        cx - w * 1.05, cy - h * 0.95,
        cx - w * 0.36, cy - h * 1.12,
        cx, cy - h * 0.82,
      )
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _HeartBlobRevealPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Sweeps a gentle curved white wave downward from top to bottom.
class _TopWaveWipePainter extends CustomPainter {
  final double progress;
  final Color color;

  const _TopWaveWipePainter({
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final y = -size.height * 0.12 + (size.height * 1.28 * progress);
    final amp = 44.0 * (1.0 - (progress - 0.5).abs() * 1.4).clamp(0.15, 1.0);

    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, y)
      ..cubicTo(
        size.width * 0.72, y - amp,
        size.width * 0.28, y + amp,
        0, y,
      )
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TopWaveWipePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}