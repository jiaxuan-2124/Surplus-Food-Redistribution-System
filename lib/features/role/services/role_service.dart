import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/screens/welcome_screen.dart';
import '../../auth/screens/google_sign_in.dart';
import '../screens/customer_main_screen.dart';
import '../screens/merchant_main_screen.dart';
import '../screens/merchant_pending_screen.dart';
import '../screens/admin_main_screen.dart';

class RoleService {
  static final SupabaseClient _supabase = Supabase.instance.client;

  /// Returns the current authenticated user, or null.
  static User? get currentUser => _supabase.auth.currentUser;

  /// Checks whether the current user account has been soft-deleted (`is_deleted = true`)
  /// or removed from `public.users`.
  static Future<bool> isAccountDeactivated() async {
    final user = currentUser;
    if (user == null) return false;

    try {
      final userDoc = await _supabase
          .from('users')
          .select('user_id, is_deleted, deleted_at')
          .eq('user_id', user.id)
          .maybeSingle();

      if (userDoc != null) {
        if (userDoc['is_deleted'] == true || userDoc['deleted_at'] != null) {
          return true;
        }
        return false;
      }

      // If no row exists in public.users, but the account already had a role in metadata,
      // it means their row in public.users was deleted.
      final metaRole = user.userMetadata?['role'] as String?;
      if (metaRole != null && metaRole.isNotEmpty) {
        return true;
      }
    } catch (_) {
      // Fallback if is_deleted column is not added yet: check if row exists
      try {
        final userDoc = await _supabase
            .from('users')
            .select('user_id')
            .eq('user_id', user.id)
            .maybeSingle();
        final metaRole = user.userMetadata?['role'] as String?;
        if (userDoc == null && metaRole != null && metaRole.isNotEmpty) {
          return true;
        }
      } catch (_) {}
    }
    return false;
  }

  /// Fetches the latest suspension reason for the current user, if available.
  static Future<String?> getLatestSuspensionReason() async {
    final user = currentUser;
    if (user == null) return null;

    try {
      final rows = await _supabase
          .from('user_suspensions')
          .select('reason, suspended_at')
          .eq('user_id', user.id)
          .order('suspended_at', ascending: false)
          .limit(1);

      if (rows.isNotEmpty) {
        final reason = rows.first['reason']?.toString().trim();
        if (reason != null && reason.isNotEmpty) {
          return reason;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Resolves the role of the current user: 'customer', 'merchant', 'administrator', or null.
  static Future<String?> getUserRole() async {
    final user = currentUser;
    if (user == null) return null;

    // 1. Check public.users table FIRST (database is authoritative source of truth)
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
      // Table may not have record yet or network error
    }

    // 2. Fallback: Query public.profiles table (if used by legacy triggers)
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

    // 3. Fallback: Check user_metadata (from initial sign-up)
    final metaRole = user.userMetadata?['role'] as String?;
    if (metaRole != null && metaRole.isNotEmpty) {
      return metaRole.toLowerCase();
    }

    return null;
  }

  /// Merchant approval state from public.merchants.approval_status:
  /// 'pending', 'approved' or 'rejected'. Defaults to 'pending' when no row
  /// is visible, so a merchant is never treated as approved by accident.
  static Future<String> getMerchantApprovalStatus() async {
    final user = currentUser;
    if (user == null) return 'pending';

    try {
      final row = await _supabase
          .from('merchants')
          .select('approval_status')
          .eq('user_id', user.id)
          .maybeSingle();

      final status = row?['approval_status'] as String?;
      if (status == 'approved' || status == 'rejected') return status!;
    } catch (e) {
      debugPrint('Could not read merchant approval status: $e');
    }
    return 'pending';
  }

  /// Fetches the current merchant's row from public.merchants.
  static Future<Map<String, dynamic>> getMerchantDetails() async {
    final user = currentUser;
    if (user == null) return {};

    try {
      final row = await _supabase
          .from('merchants')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();
      if (row != null) {
        return Map<String, dynamic>.from(row);
      }
    } catch (e) {
      debugPrint('Could not read merchant details: $e');
    }
    return {};
  }

  /// Submits a new application for a rejected merchant using the same fields
  /// as the initial merchant sign-up form, resetting approval_status to 'pending'.
  static Future<bool> reapplyMerchant({
    required String businessName,
    required String ownerName,
    required String ssmNumber,
    required String halalStatus,
    required String hygieneCert,
    required String phone,
    required String campusHub,
    Uint8List? hygieneBytes,
    Uint8List? halalBytes,
  }) async {
    final user = currentUser;
    if (user == null) return false;

    try {
      // 1. Update auth metadata so merchant profile stays in sync
      //    and reset approval_acknowledged so they will see the Approved page once approved
      try {
        await _supabase.auth.updateUser(
          UserAttributes(
            data: {
              'business_name': businessName.trim(),
              'owner_name': ownerName.trim(),
              'full_name': ownerName.trim(),
              'ssm_number': ssmNumber.trim(),
              'halal_status': halalStatus.trim(),
              'hygiene_cert': hygieneCert.trim(),
              'phone': phone.trim(),
              'campus_hub': campusHub.trim(),
              'approval_acknowledged': false,
            },
          ),
        );
      } catch (_) {}

      // 2. Upload newly selected certificate PDFs to merchant-docs & sync merchant_documents
      if (hygieneBytes != null || halalBytes != null) {
        const opts = FileOptions(contentType: 'application/pdf', upsert: true);
        final storage = _supabase.storage.from('merchant-docs');
        final docPayload = <String, dynamic>{'user_id': user.id};

        if (hygieneBytes != null) {
          final hygienePath = '${user.id}/hygiene.pdf';
          await storage.uploadBinary(hygienePath, hygieneBytes, fileOptions: opts);
          docPayload['hygiene_cert_path'] = hygienePath;
        }
        if (halalBytes != null) {
          final halalPath = '${user.id}/halal.pdf';
          await storage.uploadBinary(halalPath, halalBytes, fileOptions: opts);
          docPayload['halal_cert_path'] = halalPath;
        }

        await _supabase
            .from('merchant_documents')
            .upsert(docPayload, onConflict: 'user_id');
      }

      // 3. Update public.users owner name & phone
      try {
        await _supabase.from('users').update({
          'full_name': ownerName.trim(),
          'phone_number': phone.trim(),
        }).eq('user_id', user.id);
      } catch (_) {}

      // 4. Update public.merchants (keep business_description clean/null)
      await _supabase.from('merchants').update({
        'business_name': businessName.trim(),
        'business_address': campusHub.trim(),
        'business_description': null,
        'approval_status': 'pending',
      }).eq('user_id', user.id);

      return true;
    } catch (e) {
      debugPrint('Error submitting merchant re-application: $e');
      return false;
    }
  }

  /// Marks that the merchant has seen the "Application Approved!" screen,
  /// so their next login goes directly to the Merchant Dashboard.
  static Future<void> acknowledgeMerchantApproval() async {
    final user = currentUser;
    if (user == null) return;
    try {
      final approvedBy = await _getApprovedByTag(user.id);
      await _supabase.auth.updateUser(
        UserAttributes(
          data: {
            'approval_acknowledged': true,
            'approval_ack_tag': approvedBy,
          },
        ),
      );
    } catch (e) {
      debugPrint('Could not acknowledge merchant approval: $e');
    }
  }

  static Future<String> _getApprovedByTag(String userId) async {
    try {
      final row = await _supabase
          .from('merchants')
          .select('approval_status, approved_by')
          .eq('user_id', userId)
          .maybeSingle();
      return '${row?['approval_status']}_${row?['approved_by'] ?? 'admin'}';
    } catch (_) {
      return 'approved_admin';
    }
  }

  /// Checks whether the merchant has already viewed the "Application Approved!" screen
  /// for their current approval.
  static Future<bool> hasAcknowledgedApproval() async {
    final user = currentUser;
    if (user == null) return false;
    final ack = user.userMetadata?['approval_acknowledged'] == true;
    if (!ack) return false;
    final savedTag = user.userMetadata?['approval_ack_tag'] as String?;
    final currentTag = await _getApprovedByTag(user.id);
    return savedTag == currentTag;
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
    if (await isAccountDeactivated()) {
      final reason = await getLatestSuspensionReason();
      try {
        await _supabase.auth.signOut();
      } catch (_) {}
      if (!context.mounted) return;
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
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (route) => false,
      );
      return;
    }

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
      // Merchants must be approved by an administrator before using the app
      final status = await getMerchantApprovalStatus();
      final acknowledged = status == 'approved'
          ? await hasAcknowledgedApproval()
          : false;
      if (!context.mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => (status == 'approved' && acknowledged)
              ? MerchantMainScreen(initialIndex: openProfile ? 3 : 0)
              : MerchantPendingScreen(status: status),
        ),
        (route) => false,
      );
    } else if (role == 'administrator') {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const AdminMainScreen()),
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
