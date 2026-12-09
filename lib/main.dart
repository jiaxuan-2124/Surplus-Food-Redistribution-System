import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'features/auth/screens/welcome_screen.dart';
import 'features/auth/screens/login_screen.dart';          // Import your LoginScreen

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
      home: const WelcomeScreen(),
      // ADDED: named routes so any screen can open the food listing screens
      routes: {
        '/customer-home': (_) => const CustomerHomeScreen(),
        '/merchant-dashboard': (_) => const MerchantDashboardScreen(),
        '/admin-listings': (_) => const AdminListingModerationScreen(),
      },
    );
  }
}