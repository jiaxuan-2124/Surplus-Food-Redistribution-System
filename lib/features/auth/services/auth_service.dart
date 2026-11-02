import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user session
  User? get currentUser => _supabase.auth.currentUser;

  // Sign Up for Customer (matric number is now optional)
  Future<AuthResponse> signUpStudent({
    required String fullName,
    String? matricNo,
    required String phone,
    required String email,
    required String campusHub,
    required String password,
  }) async {
    final response = await _supabase.auth.signUp(
      email: email,
      password: password,
      data: {
        'role': 'customer',
        'full_name': fullName,
        // Only saved when a matric number is given
        if (matricNo != null && matricNo.trim().isNotEmpty)
          'matric_no': matricNo.trim(),
        'phone': phone,
        'campus_hub': campusHub,
      },
    );
    return response;
  }

  // Sign Up for Merchant
  Future<AuthResponse> signUpMerchant({
    required String businessName,
    required String ownerName,
    required String ssmNumber,
    required String halalStatus,
    required String email,
    required String phone,
    required String campusHub,
    required String password,
  }) async {
    final response = await _supabase.auth.signUp(
      email: email,
      password: password,
      data: {
        'role': 'merchant',
        'business_name': businessName,
        'owner_name': ownerName,
        'ssm_number': ssmNumber,
        'halal_status': halalStatus,
        'phone': phone,
        'campus_hub': campusHub,
      },
    );
    return response;
  }

  // Sign In with Email (older student accounts can still use a matric number)
  Future<AuthResponse> signIn({
    required String emailOrMatric,
    required String password,
  }) async {
    String emailToUse = emailOrMatric.trim();

    // If the user enters a matric number (e.g., B032410543),
    // append the student email domain
    if (!emailToUse.contains('@')) {
      emailToUse = '${emailToUse.toLowerCase()}@student.utem.edu.my';
    }

    final response = await _supabase.auth.signInWithPassword(
      email: emailToUse,
      password: password,
    );
    return response;
  }

  // Sign Out
  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  // Password Reset (the reset screens call Supabase directly, so this
  // helper is not used by them)
  Future<void> resetPassword({required String emailOrMatric}) async {
    String emailToUse = emailOrMatric.trim();
    if (!emailToUse.contains('@')) {
      emailToUse = '${emailToUse.toLowerCase()}@student.utem.edu.my';
    }
    await _supabase.auth.resetPasswordForEmail(emailToUse);
  }
}