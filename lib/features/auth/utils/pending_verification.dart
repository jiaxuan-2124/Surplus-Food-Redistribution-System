import 'package:shared_preferences/shared_preferences.dart';

class PendingVerification {
  final String email;
  final bool merchant;

  const PendingVerification(this.email, this.merchant);

  static const String _emailKey = 'pending_verify_email';
  static const String _merchantKey = 'pending_verify_merchant';

  static Future<void> save(String email, {required bool merchant}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_emailKey, email);
      await prefs.setBool(_merchantKey, merchant);
    } catch (_) {}
  }

  static Future<PendingVerification?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final email = prefs.getString(_emailKey);
      if (email == null || email.isEmpty) return null;
      return PendingVerification(email, prefs.getBool(_merchantKey) ?? false);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_emailKey);
      await prefs.remove(_merchantKey);
    } catch (_) {}
  }
}