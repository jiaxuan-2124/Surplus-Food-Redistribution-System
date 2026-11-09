import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminService {
  static final SupabaseClient _supabase = Supabase.instance.client;

  static Map<String, dynamic> _parseDescription(dynamic rawDesc) {
    if (rawDesc == null) return {};
    final text = rawDesc.toString().trim();
    if (text.startsWith('{') && text.endsWith('}')) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }
    return text.isNotEmpty ? {'note': text} : {};
  }

  /// Fetches all merchants live from Supabase.
  /// Merges `public.users` (role='merchant') and `public.merchants` so all data is live.
  static Future<List<Map<String, dynamic>>> fetchMerchants() async {
    try {
      // 1. Fetch all users whose role is merchant
      final List<dynamic> usersResp = await _supabase
          .from('users')
          .select()
          .eq('role', 'merchant');

      // 2. Fetch all merchant profile records
      List<dynamic> merchantsResp = [];
      try {
        merchantsResp = await _supabase.from('merchants').select();
      } catch (e) {
        debugPrint('Note: public.merchants select: $e');
      }

      final Map<String, Map<String, dynamic>> merchantsByUserId = {
        for (var m in merchantsResp)
          if (m['user_id'] != null) m['user_id'].toString(): Map<String, dynamic>.from(m)
      };

      final List<Map<String, dynamic>> result = [];

      for (var u in usersResp) {
        if (u['is_deleted'] == true || u['deleted_at'] != null) {
          continue;
        }
        final userId = u['user_id']?.toString() ?? '';
        final mData = merchantsByUserId[userId] ?? {};
        final extra = _parseDescription(mData['business_description']);

        final businessName = (mData['business_name'] ??
                u['business_name'] ??
                '${u['full_name'] ?? 'F&B'} Store')
            .toString();

        final ownerName = (extra['owner_name'] ??
                u['full_name'] ??
                mData['owner_name'] ??
                'Owner')
            .toString();
        final campusHub = (extra['campus_hub'] ??
                mData['business_address'] ??
                u['campus_hub'] ??
                'UTeM Kampus Induk')
            .toString();

        final ssmNo = (extra['ssm_number'] ??
                mData['ssm_number'] ??
                u['ssm_number'] ??
                '002891942-T')
            .toString();
        final halalCert = (extra['halal_status'] ??
                mData['halal_status'] ??
                u['halal_status'] ??
                'JAKIM.700-2/3/1 042-08/2024')
            .toString();
        final hygieneGrade = (mData['hygiene_grade'] ?? 'Grade A').toString();
        final approvalStatus = (mData['approval_status'] ?? 'pending').toString().toLowerCase();
        final rawNote = (extra['note'] ?? mData['note'] ?? '').toString().trim();

        result.add({
          'user_id': userId,
          'business_name': businessName,
          'owner_name': ownerName,
          'campus_hub': campusHub,
          'ssm_number': ssmNo,
          'halal_status': halalCert,
          'hygiene_grade': hygieneGrade,
          'approval_status': approvalStatus, // 'pending', 'approved', 'rejected'
          'note': rawNote.isNotEmpty
              ? rawNote
              : 'Application submitted. Awaiting admin review.',
        });
      }

      return result;
    } catch (e) {
      debugPrint('Error fetching merchants: $e');
      return [];
    }
  }

  /// Approves or rejects a merchant by updating public.merchants in Supabase.
  static Future<bool> updateMerchantApproval({
    required String merchantUserId,
    required String status, // 'approved' or 'rejected'
    required String businessName,
    required String businessAddress,
  }) async {
    try {
      final currentAdmin = _supabase.auth.currentUser;

      await _supabase.from('merchants').upsert({
        'user_id': merchantUserId,
        'business_name': businessName,
        'business_address': businessAddress,
        'approval_status': status,
        'approved_by': currentAdmin?.id,
      });

      return true;
    } catch (e) {
      debugPrint('Error updating merchant approval: $e');
      return false;
    }
  }

  /// Fetches all registered users live from Supabase (RBAC overview).
  static Future<List<Map<String, dynamic>>> fetchAllUsers() async {
    try {
      final List<dynamic> users = await _supabase
          .from('users')
          .select()
          .order('created_at', ascending: false);

      List<dynamic> merchants = [];
      try {
        merchants = await _supabase.from('merchants').select('user_id, business_name, business_address');
      } catch (_) {}

      final Map<String, Map<String, dynamic>> merchantsMap = {
        for (var m in merchants)
          if (m['user_id'] != null) m['user_id'].toString(): Map<String, dynamic>.from(m)
      };

      final List<Map<String, dynamic>> result = [];

      for (var u in users) {
        final userId = u['user_id']?.toString() ?? '';
        final role = (u['role'] ?? 'customer').toString().toLowerCase();
        final email = (u['email'] ?? '').toString();
        final fullName = (u['full_name'] ?? 'User').toString();
        final matricNo = u['matric_no'] ?? u['username'] ?? '';
        final isSuspended = u['is_deleted'] == true || u['deleted_at'] != null;

        String location = 'UTeM Kampus Induk';
        if (role == 'merchant') {
          final mData = merchantsMap[userId];
          location = (mData?['business_name'] ?? u['campus_hub'] ?? 'Kafe Lestari FTMK, UTeM').toString();
        } else if (role == 'administrator') {
          location = 'FTMK Building, UTeM Durian Tunggal';
        } else {
          location = (u['campus_hub'] ?? 'UTeM Kampus Induk').toString();
        }

        result.add({
          'user_id': userId,
          'full_name': fullName,
          'role': role, // 'customer', 'merchant', 'administrator'
          'email': email,
          'location': location,
          'matric_no': matricNo.toString().isNotEmpty ? matricNo.toString() : null,
          'is_suspended': isSuspended,
        });
      }

      return result;
    } catch (e) {
      debugPrint('Error fetching all users: $e');
      return [];
    }
  }

  /// Suspends or unsuspends a user account by toggling `is_deleted` in `public.users`.
  static Future<bool> setUserSuspended({
    required String userId,
    required bool suspend,
  }) async {
    try {
      await _supabase
          .from('users')
          .update({'is_deleted': suspend})
          .eq('user_id', userId);
      return true;
    } catch (e) {
      debugPrint('Error updating user suspension status: $e');
      return false;
    }
  }
}

