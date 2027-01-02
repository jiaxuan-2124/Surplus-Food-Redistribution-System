import 'package:supabase_flutter/supabase_flutter.dart';

class LoginLockStatus {
  final int attempts;
  final int secondsLeft;

  const LoginLockStatus(this.attempts, this.secondsLeft);

  bool get locked => secondsLeft > 0;
}

class LoginLockService {
  static SupabaseClient get _db => Supabase.instance.client;

  static String toEmail(String identifier) {
    final value = identifier.trim();
    if (value.contains('@')) return value.toLowerCase();
    return '${value.toLowerCase()}@student.utem.edu.my';
  }

  static LoginLockStatus _parse(dynamic res) {
    if (res is List && res.isNotEmpty && res.first is Map) {
      final row = res.first as Map;
      return LoginLockStatus(
        (row['attempts'] as num?)?.toInt() ?? 0,
        (row['seconds_left'] as num?)?.toInt() ?? 0,
      );
    }
    return const LoginLockStatus(0, 0);
  }

  static Future<LoginLockStatus> check(String identifier) async {
    try {
      final res = await _db.rpc(
        'check_login_lock',
        params: {'p_email': toEmail(identifier)},
      );
      return _parse(res);
    } catch (_) {
      return const LoginLockStatus(0, 0);
    }
  }

  static Future<LoginLockStatus> recordFailure(String identifier) async {
    try {
      final res = await _db.rpc(
        'record_failed_login',
        params: {'p_email': toEmail(identifier)},
      );
      return _parse(res);
    } catch (_) {
      return const LoginLockStatus(0, 0);
    }
  }

  static Future<void> clear() async {
    try {
      await _db.rpc('clear_my_login_failures');
    } catch (_) {}
  }

  static Future<List<Map<String, dynamic>>> listLocked() async {
    final res = await _db.rpc('admin_list_locked_accounts');
    return (res as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}