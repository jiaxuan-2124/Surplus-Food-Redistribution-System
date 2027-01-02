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
  /// Merges `public.users` (role='merchant'), `public.merchants` and
  /// `public.merchant_documents` (uploaded certificate PDFs).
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

      // 3. Fetch uploaded certificate files
      List<dynamic> docsResp = [];
      try {
        docsResp = await _supabase.from('merchant_documents').select();
      } catch (e) {
        debugPrint('Note: public.merchant_documents select: $e');
      }

      final Map<String, Map<String, dynamic>> merchantsByUserId = {
        for (var m in merchantsResp)
          if (m['user_id'] != null) m['user_id'].toString(): Map<String, dynamic>.from(m)
      };

      final Map<String, Map<String, dynamic>> docsByUserId = {
        for (var d in docsResp)
          if (d['user_id'] != null)
            d['user_id'].toString(): Map<String, dynamic>.from(d)
      };

      final List<Map<String, dynamic>> result = [];

      for (var u in usersResp) {
        if (u['is_deleted'] == true || u['deleted_at'] != null) {
          continue;
        }
        final userId = u['user_id']?.toString() ?? '';
        final mData = merchantsByUserId[userId] ?? {};
        final docs = docsByUserId[userId] ?? {};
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
                'Not provided')
            .toString();
        final approvalStatus = (mData['approval_status'] ?? 'pending').toString().toLowerCase();
        final rawNote = (extra['note'] ?? mData['note'] ?? '').toString().trim();
        final rejectionReason =
            (extra['rejection_reason'] ?? '').toString().trim();

        result.add({
          'user_id': userId,
          'business_name': businessName,
          'owner_name': ownerName,
          'campus_hub': campusHub,
          'ssm_number': ssmNo,
          'halal_path': docs['halal_cert_path'],
          'hygiene_path': docs['hygiene_cert_path'],
          'approval_status': approvalStatus, // 'pending', 'approved', 'rejected'
          'rejection_reason': rejectionReason,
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

  /// Creates a temporary link (5 minutes) so the admin can open a private PDF.
  static Future<String?> getCertificateUrl(String path) async {
    try {
      return await _supabase.storage
          .from('merchant-docs')
          .createSignedUrl(path, 300);
    } catch (e) {
      debugPrint('Error creating certificate link: $e');
      return null;
    }
  }

  /// Approves or rejects a merchant by updating public.merchants in Supabase.
  static Future<bool> updateMerchantApproval({
    required String merchantUserId,
    required String status, // 'approved', 'rejected', or 'pending'
    required String businessName,
    required String businessAddress,
    String? rejectionReason,
  }) async {
    try {
      final currentAdmin = _supabase.auth.currentUser;

      // Preserve existing business_description JSON while storing/clearing rejection_reason
      Map<String, dynamic> descMap = {};
      try {
        final existing = await _supabase
            .from('merchants')
            .select('business_description')
            .eq('user_id', merchantUserId)
            .maybeSingle();
        descMap = _parseDescription(existing?['business_description']);
      } catch (_) {}

      if (status == 'rejected' &&
          rejectionReason != null &&
          rejectionReason.trim().isNotEmpty) {
        descMap['rejection_reason'] = rejectionReason.trim();
      } else if (status == 'approved' || status == 'pending') {
        descMap.remove('rejection_reason');
      }

      await _supabase.from('merchants').upsert({
        'user_id': merchantUserId,
        'business_name': businessName,
        'business_address': businessAddress,
        'business_description': jsonEncode(descMap),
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
        merchants = await _supabase
            .from('merchants')
            .select('user_id, business_name, business_address, approval_status');
      } catch (_) {}

      final Map<String, Map<String, dynamic>> merchantsMap = {
        for (var m in merchants)
          if (m['user_id'] != null)
            m['user_id'].toString(): Map<String, dynamic>.from(m)
      };

      // Fetch suspension history grouped by user_id
      final Map<String, List<Map<String, dynamic>>> suspensionsMap = {};
      try {
        final List<dynamic> suspensions = await _supabase
            .from('user_suspensions')
            .select()
            .order('suspended_at', ascending: false);

        for (var s in suspensions) {
          final uid = s['user_id']?.toString() ?? '';
          if (uid.isNotEmpty) {
            suspensionsMap.putIfAbsent(uid, () => []).add(
                  Map<String, dynamic>.from(s),
                );
          }
        }
      } catch (_) {
        // Table may not be created yet
      }

      final List<Map<String, dynamic>> result = [];

      for (var u in users) {
        final userId = u['user_id']?.toString() ?? '';
        final role = (u['role'] ?? 'customer').toString().toLowerCase();
        final email = (u['email'] ?? '').toString();
        final fullName = (u['full_name'] ?? 'User').toString();
        final username = (u['username'] ?? '').toString();
        final phone = (u['phone_number'] ?? '').toString();
        final createdAt = u['created_at']?.toString();
        final deletedAt = u['deleted_at']?.toString();
        final isSuspended = u['is_deleted'] == true || u['deleted_at'] != null;

        final mData = merchantsMap[userId];
        String location = 'UTeM Kampus Induk';
        if (role == 'merchant') {
          location = (mData?['business_name'] ??
                  u['campus_hub'] ??
                  'Kafe Lestari FTMK, UTeM')
              .toString();
        } else if (role == 'administrator') {
          location = 'FTMK Building, UTeM Durian Tunggal';
        } else {
          location = (u['campus_hub'] ?? 'UTeM Kampus Induk').toString();
        }

        final history = List<Map<String, dynamic>>.from(
          suspensionsMap[userId] ?? const [],
        );
        if (history.isEmpty && isSuspended) {
          history.add({
            'reason': 'Account suspended by administrator',
            'suspended_at': deletedAt ?? createdAt,
            'lifted_at': null,
          });
        }

        result.add({
          'user_id': userId,
          'full_name': fullName,
          'username': username,
          'phone_number': phone,
          'role': role, // 'customer', 'merchant', 'administrator'
          'email': email,
          'location': location,
          'campus_hub': mData?['business_address'] ?? u['campus_hub'] ?? 'UTeM Kampus Induk',
          'business_name': mData?['business_name'],
          'approval_status': mData?['approval_status'],
          'created_at': createdAt,
          'deleted_at': deletedAt,
          'is_suspended': isSuspended,
          'suspension_count': history.length,
          'suspension_history': history,
        });
      }

      return result;
    } catch (e) {
      debugPrint('Error fetching all users: $e');
      return [];
    }
  }

  /// Suspends or unsuspends a user account by toggling `is_deleted` in `public.users`
  /// and recording the suspension reason / lift timestamp in `public.user_suspensions`.
  static Future<bool> setUserSuspended({
    required String userId,
    required bool suspend,
    String? reason,
  }) async {
    try {
      final currentAdmin = _supabase.auth.currentUser;

      await _supabase
          .from('users')
          .update({'is_deleted': suspend})
          .eq('user_id', userId);

      // Record in public.user_suspensions if table exists
      try {
        if (suspend) {
          await _supabase.from('user_suspensions').insert({
            'user_id': userId,
            'reason': (reason != null && reason.trim().isNotEmpty)
                ? reason.trim()
                : 'Policy violation',
            'suspended_by': currentAdmin?.id,
          });
        } else {
          await _supabase
              .from('user_suspensions')
              .update({
                'lifted_at': DateTime.now().toUtc().toIso8601String(),
                'lifted_by': currentAdmin?.id,
              })
              .eq('user_id', userId)
              .filter('lifted_at', 'is', null);
        }
      } catch (e) {
        debugPrint('Note: user_suspensions log skipped ($e)');
      }

      return true;
    } catch (e) {
      debugPrint('Error updating user suspension status: $e');
      return false;
    }
  }
}