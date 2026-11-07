import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/screens/welcome_screen.dart';
import '../../auth/screens/google_sign_in.dart';
import '../screens/customer_main_screen.dart';
import '../screens/merchant_main_screen.dart';

class RoleService {
  static final SupabaseClient _supabase = Supabase.instance.client;

  /// Returns the current authenticated user, or null.
  static User? get currentUser => _supabase.auth.currentUser;

  /// Resolves the role of the current user: 'customer', 'merchant', 'administrator', or null.
  static Future<String?> getUserRole() async {
    final user = currentUser;
    if (user == null) return null;

    // 1. Check user_metadata first (fastest, set during sign-up)
    final metaRole = user.userMetadata?['role'] as String?;
    if (metaRole != null && metaRole.isNotEmpty) {
      return metaRole.toLowerCase();
    }

    // 2. Fallback: Query public.users table
    try {
      final userDoc = await _supabase
          .from('users')
          .select('role')
          .eq('user_id', user.id)
          .maybeSingle();

      if (userDoc != null && userDoc['role'] != null) {
        return (userDoc['role'] as String).toLowerCase();
      }
    } catch (_) {
      // Table may not have record yet or offline
    }

    // 3. Fallback: Query public.profiles table (if used by any trigger)
    try {
      final profileDoc = await _supabase
          .from('profiles')
          .select('role')
          .eq('id', user.id)
          .maybeSingle();

      if (profileDoc != null && profileDoc['role'] != null) {
        return (profileDoc['role'] as String).toLowerCase();
      }
    } catch (_) {}

    return null;
  }

  /// Retrieves user profile details from metadata and database.
  static Future<Map<String, dynamic>> getUserProfile() async {
    final user = currentUser;
    if (user == null) return {};

    final metadata = Map<String, dynamic>.from(user.userMetadata ?? {});
    metadata['email'] = user.email ?? metadata['email'] ?? '';
    metadata['id'] = user.id;

    // Merge with DB public.users if available
    try {
      final userDoc = await _supabase
          .from('users')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();
      if (userDoc != null) {
        metadata.addAll(userDoc);
      }
    } catch (_) {}

    return metadata;
  }

  /// Updates customer profile preferences in metadata.
  static Future<void> updateCustomerPreferences({
    required String fullName,
    required String phone,
    required String campusHub,
    required bool halalOnly,
  }) async {
    await _supabase.auth.updateUser(
      UserAttributes(
        data: {
          'full_name': fullName,
          'phone': phone,
          'campus_hub': campusHub,
          'halal_only': halalOnly,
        },
      ),
    );
  }

  /// Navigates the user to their role-specific home shell or profile tab.
  /// If [openProfile] is true, opens directly on the Profile/Store tab (index 3).
  static Future<void> navigateToRoleHome(
    BuildContext context, {
    bool openProfile = false,
  }) async {
    final role = await getUserRole();

    if (!context.mounted) return;

    if (role == 'customer') {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => CustomerMainScreen(initialIndex: openProfile ? 3 : 0),
        ),
        (route) => false,
      );
    } else if (role == 'merchant') {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => MerchantMainScreen(initialIndex: openProfile ? 3 : 0),
        ),
        (route) => false,
      );
    } else {
      // User has no role assigned yet (e.g. fresh OAuth sign-in)
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const CompleteProfileScreen(),
        ),
        (route) => false,
      );
    }
  }

  /// Signs the user out of Supabase and redirects cleanly to the WelcomeScreen.
  static Future<void> signOut(BuildContext context) async {
    try {
      await _supabase.auth.signOut();
    } catch (e) {
      debugPrint('Error during sign out: $e');
    }

    if (!context.mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }
}

