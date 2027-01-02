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
  bool _showWelcome = false;
  late final AnimationController _splashCtrl;
  late final Animation<double> _logoFade;
  late final Animation<double> _logoScale;
  late final Animation<double> _titleFade;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _taglineFade;
  late final Animation<Offset> _taglineSlide;

  @override
  void initState() {
    super.initState();
    _splashCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );

    _logoFade = CurvedAnimation(
      parent: _splashCtrl,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(
        parent: _splashCtrl,
        curve: const Interval(0.0, 0.62, curve: Curves.easeOutBack),
      ),
    );

    _titleFade = CurvedAnimation(
      parent: _splashCtrl,
      curve: const Interval(0.25, 0.75, curve: Curves.easeOut),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _splashCtrl,
        curve: const Interval(0.25, 0.75, curve: Curves.easeOutCubic),
      ),
    );

    _taglineFade = CurvedAnimation(
      parent: _splashCtrl,
      curve: const Interval(0.48, 0.95, curve: Curves.easeOut),
    );
    _taglineSlide = Tween<Offset>(
      begin: const Offset(0, 0.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _splashCtrl,
        curve: const Interval(0.48, 0.95, curve: Curves.easeOutCubic),
      ),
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
    final minSplash = Future.delayed(const Duration(milliseconds: 1550));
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
    // Animated SecondPlate splash screen matching the native launch background
    return Scaffold(
      backgroundColor: const Color(0xFFFDFBEF),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FadeTransition(
                opacity: _logoFade,
                child: ScaleTransition(
                  scale: _logoScale,
                  child: Image.asset(
                    'assets/logo.png',
                    width: 190,
                    height: 190,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FadeTransition(
                opacity: _titleFade,
                child: SlideTransition(
                  position: _titleSlide,
                  child: RichText(
                    text: const TextSpan(
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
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
                ),
              ),
              const SizedBox(height: 8),
              FadeTransition(
                opacity: _taglineFade,
                child: SlideTransition(
                  position: _taglineSlide,
                  child: const Text(
                    'Give Food a Second Chance.',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF1B432C),
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}