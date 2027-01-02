import 'package:supabase_flutter/supabase_flutter.dart';

/// Result returned by Supabase `verify_pickup` RPC when a merchant scans a pass.
class PickupVerificationResult {
  final String reservationId;
  final String passCode;
  final String foodName;
  final int quantity;
  final double totalPrice;
  final String customerName;
  final String paymentMethod;
  final DateTime verifiedAt;

  const PickupVerificationResult({
    required this.reservationId,
    required this.passCode,
    required this.foodName,
    required this.quantity,
    required this.totalPrice,
    required this.customerName,
    required this.paymentMethod,
    required this.verifiedAt,
  });

  factory PickupVerificationResult.fromMap(Map<String, dynamic> m) =>
      PickupVerificationResult(
        reservationId: m['reservation_id'].toString(),
        passCode: m['pass_code'].toString(),
        foodName: (m['food_name'] ?? 'Food Item').toString(),
        quantity: (m['quantity'] as num?)?.toInt() ?? 1,
        totalPrice: (m['total_price'] as num?)?.toDouble() ?? 0.0,
        customerName: (m['customer_name'] ?? 'Customer').toString(),
        paymentMethod: (m['payment_method'] ?? 'Paid').toString(),
        verifiedAt: m['verified_at'] != null
            ? DateTime.parse(m['verified_at'].toString()).toLocal()
            : DateTime.now(),
      );

  String get portionsLabel => '$quantity portion${quantity == 1 ? '' : 's'}';
  String get priceLabel =>
      totalPrice == 0 ? 'FREE' : 'RM${totalPrice.toStringAsFixed(2)}';
}

/// Handles reading customer QR pickup tokens and verifying pickups for merchants.
class PickupQrService {
  final SupabaseClient _db = Supabase.instance.client;

  /// Fetches the `qr_code_token` for a reservation from `public.pick_up_verification`.
  Future<String?> fetchQrToken(String reservationId) async {
    final row = await _db
        .from('pick_up_verification')
        .select('qr_code_token')
        .eq('reservation_id', reservationId)
        .maybeSingle();
    return row?['qr_code_token'] as String?;
  }

  /// Merchant verifies a scanned QR token (SPQR-...) or manual pass code (SFRS-XXXXXX).
  Future<PickupVerificationResult> verifyPickup(String code) async {
    final raw = await _db.rpc(
      'verify_pickup',
      params: {'p_code': code.trim()},
    );
    return PickupVerificationResult.fromMap(
      Map<String, dynamic>.from(raw as Map),
    );
  }

  /// Loads persistent verified pickup history for the logged-in merchant
  /// (RLS restricts `pick_up_verification` to the merchant's own listings).
  /// Optionally filters by a local [from]..[to] date/time window.
  Future<List<PickupVerificationResult>> fetchScanHistory({
    DateTime? from,
    DateTime? to,
  }) async {
    var query = _db
        .from('pick_up_verification')
        .select(
          'reservation_id, verified_at, '
          'reservations(quantity, total_price, customer_id, '
          'food_listings(food_name), payment(payment_method))',
        )
        .eq('verification_status', 'verified');

    if (from != null) {
      query = query.gte('verified_at', from.toUtc().toIso8601String());
    }
    if (to != null) {
      query = query.lte('verified_at', to.toUtc().toIso8601String());
    }

    final rows = await query
        .order('verified_at', ascending: false)
        .limit(from != null || to != null ? 200 : 50);

    final results = <PickupVerificationResult>[];
    for (final row in rows) {
      final resId = row['reservation_id']?.toString() ?? '';
      if (resId.isEmpty) continue;
      final shortHex = resId.replaceAll('-', '');
      final passCode =
          'SFRS-${shortHex.substring(0, shortHex.length >= 6 ? 6 : shortHex.length).toUpperCase()}';

      final rMap = row['reservations'] is Map
          ? Map<String, dynamic>.from(row['reservations'] as Map)
          : <String, dynamic>{};
      final fMap = rMap['food_listings'] is Map
          ? Map<String, dynamic>.from(rMap['food_listings'] as Map)
          : <String, dynamic>{};

      String paymentMethod =
          ((rMap['total_price'] as num?)?.toDouble() ?? 0) == 0
              ? 'Free Donation'
              : 'Paid';
      final pRaw = rMap['payment'];
      if (pRaw is Map && pRaw['payment_method'] != null) {
        paymentMethod = pRaw['payment_method'].toString();
      } else if (pRaw is List &&
          pRaw.isNotEmpty &&
          pRaw.first is Map &&
          pRaw.first['payment_method'] != null) {
        paymentMethod = pRaw.first['payment_method'].toString();
      }

      results.add(
        PickupVerificationResult(
          reservationId: resId,
          passCode: passCode,
          foodName: (fMap['food_name'] ?? 'Surplus Food').toString(),
          quantity: (rMap['quantity'] as num?)?.toInt() ?? 1,
          totalPrice: (rMap['total_price'] as num?)?.toDouble() ?? 0.0,
          customerName: 'Verified Customer',
          paymentMethod: paymentMethod,
          verifiedAt: row['verified_at'] != null
              ? DateTime.parse(row['verified_at'].toString()).toLocal()
              : DateTime.now(),
        ),
      );
    }
    return results;
  }

  /// Turns database / RPC exceptions into clear messages for the merchant scanner.
  static String friendlyError(Object e) {
    final raw = e is PostgrestException ? e.message : e.toString();
    final lower = raw.toLowerCase();

    if (lower.contains('already been collected')) {
      return 'This pass has already been collected and redeemed.';
    }
    if (lower.contains('different merchant')) {
      return 'This pass belongs to a different merchant.';
    }
    if (lower.contains('cancelled')) {
      return 'This reservation was cancelled.';
    }
    if (lower.contains('not been paid')) {
      return 'This reservation has not been paid yet.';
    }
    if (lower.contains('pickup window has already ended')) {
      return 'The pickup window for this pass has already ended.';
    }
    if (lower.contains('invalid qr') || lower.contains('no matching pickup')) {
      return 'Invalid QR pass. No matching pickup found.';
    }
    if (lower.contains('function') && lower.contains('verify_pickup')) {
      return 'Pickup verification is not set up in Supabase yet (run 03_payment_and_pickup_qr.sql).';
    }
    return 'Could not verify pickup. Please try again.';
  }
}
