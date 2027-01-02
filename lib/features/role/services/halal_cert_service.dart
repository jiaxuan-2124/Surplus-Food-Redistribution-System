import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

class HalalCertService {
  static SupabaseClient get _db => Supabase.instance.client;

  static Future<void> submit(Uint8List bytes, String fileName) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) throw Exception('Not signed in');

    final path = '$uid/halal_${DateTime.now().millisecondsSinceEpoch}.pdf';
    await _db.storage.from('merchant-docs').uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'application/pdf',
            upsert: false,
          ),
        );
    await _db.rpc('submit_halal_cert', params: {
      'p_path': path,
      'p_file_name': fileName,
    });
  }

  static Future<List<Map<String, dynamic>>> listRequests() async {
    final res = await _db.rpc('admin_list_halal_requests');
    return (res as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  static Future<void> review(
    String merchantUserId, {
    required bool approve,
    String? note,
  }) async {
    await _db.rpc('admin_review_halal', params: {
      'p_user_id': merchantUserId,
      'p_approve': approve,
      'p_note': note,
    });
  }
}