import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  User? get currentUser => _supabase.auth.currentUser;

  static bool isDuplicateSignup(AuthResponse response) {
    final user = response.user;
    return user != null && (user.identities?.isEmpty ?? false);
  }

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
        if (matricNo != null && matricNo.trim().isNotEmpty)
          'matric_no': matricNo.trim(),
        'phone': phone,
        'campus_hub': campusHub,
      },
    );
    return response;
  }

  Future<AuthResponse> signUpMerchant({
    required String businessName,
    required String ownerName,
    required String ssmNumber,
    required String halalStatus,
    required String hygieneCert,
    required String email,
    required String phone,
    required String campusHub,
    required String password,
    Uint8List? halalBytes,
    required Uint8List hygieneBytes,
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
        'hygiene_cert': hygieneCert,
        'phone': phone,
        'campus_hub': campusHub,
      },
    );

    if (response.session != null && !isDuplicateSignup(response)) {
      await uploadMerchantDocs(
        hygieneBytes: hygieneBytes,
        halalBytes: halalBytes,
      );
    }

    return response;
  }

  Future<void> uploadMerchantDocs({
    required Uint8List hygieneBytes,
    Uint8List? halalBytes,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) {
      throw Exception('No signed in user');
    }

    const opts = FileOptions(contentType: 'application/pdf', upsert: true);
    final storage = _supabase.storage.from('merchant-docs');

    final hygienePath = '$userId/hygiene.pdf';
    await storage.uploadBinary(hygienePath, hygieneBytes, fileOptions: opts);

    String? halalPath;
    if (halalBytes != null) {
      halalPath = '$userId/halal.pdf';
      await storage.uploadBinary(halalPath, halalBytes, fileOptions: opts);
    }

    await _supabase.from('merchant_documents').upsert({
      'user_id': userId,
      'hygiene_cert_path': hygienePath,
      'halal_cert_path': halalPath,
    }, onConflict: 'user_id');
  }

  Future<AuthResponse> verifySignupCode({
    required String email,
    required String token,
  }) {
    return _supabase.auth.verifyOTP(
      email: email,
      token: token,
      type: OtpType.signup,
    );
  }

  Future<void> resendSignupCode(String email) async {
    await _supabase.auth.resend(type: OtpType.signup, email: email);
  }

  Future<AuthResponse> signIn({
    required String emailOrMatric,
    required String password,
  }) async {
    String emailToUse = emailOrMatric.trim();

    if (!emailToUse.contains('@')) {
      emailToUse = '${emailToUse.toLowerCase()}@student.utem.edu.my';
    }

    final response = await _supabase.auth.signInWithPassword(
      email: emailToUse,
      password: password,
    );
    return response;
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  Future<void> resetPassword({required String emailOrMatric}) async {
    String emailToUse = emailOrMatric.trim();
    if (!emailToUse.contains('@')) {
      emailToUse = '${emailToUse.toLowerCase()}@student.utem.edu.my';
    }

    final unverified = await _supabase.rpc(
      'is_email_unverified',
      params: {'p_email': emailToUse},
    );
    if (unverified == true) {
      throw const AuthException(
        'Please verify your email first before resetting the password.',
      );
    }

    await _supabase.auth.resetPasswordForEmail(emailToUse);
  }
}