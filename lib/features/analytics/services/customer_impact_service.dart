import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/customer_impact_data.dart';

class CustomerImpactService {
  final SupabaseClient _supabase = Supabase.instance.client;

  static const double foodWeightPerMeal = 0.42;
  static const double co2PerKg = 1.85;

  Future<CustomerImpactData> getCustomerImpact() async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw StateError('Please log in to view your impact.');
    }

    // 1. Retrieve the current customer's reservations.
    final reservations = await _supabase
        .from('reservations')
        .select('''
          reservation_id,
          listing_id,
          quantity,
          total_price,
          reservation_status,
          reserved_at
        ''')
        .eq('customer_id', user.id)
        .order('reserved_at', ascending: false);

    if (reservations.isEmpty) {
      return CustomerImpactData.empty();
    }

    final reservationIds = reservations
        .map((row) => row['reservation_id'] as String)
        .toSet()
        .toList();

    final listingIds = reservations
        .map((row) => row['listing_id'] as String)
        .toSet()
        .toList();

    // 2. Retrieve food listing information.
    final listings = await _supabase
        .from('food_listings')
        .select('''
          listing_id,
          merchant_id,
          food_name,
          original_price
        ''')
        .inFilter('listing_id', listingIds);

    // 3. Retrieve payment records.
    final payments = await _supabase
        .from('payment')
        .select('''
          reservation_id,
          payment_method,
          payment_status,
          amount,
          paid_at
        ''')
        .inFilter('reservation_id', reservationIds)
        .order('paid_at', ascending: false, nullsFirst: false);

    // 4. Retrieve pickup verification records.
    final verifications = await _supabase
        .from('pick_up_verification')
        .select('reservation_id, verification_status')
        .inFilter('reservation_id', reservationIds);

    // 5. Retrieve actual merchant business names.
    final Map<String, String> merchantNames = {};

    final merchants = await _supabase.rpc('get_customer_merchant_names');

    for (final merchant in merchants as List) {
      final merchantId = merchant['merchant_id'] as String;
      final businessName = merchant['business_name'] as String?;

      merchantNames[merchantId] = businessName ?? 'Unknown Merchant';
    }

    // 6. Prepare lookup maps.
    final listingMap = {
      for (final listing in listings) listing['listing_id']: listing,
    };

    final Map<String, Map<String, dynamic>> paymentMap = {};

    for (final payment in payments) {
      final id = payment['reservation_id'] as String;

      paymentMap.putIfAbsent(id, () => payment);
    }

    final verifiedIds = verifications
        .where((row) => row['verification_status'] == 'verified')
        .map((row) => row['reservation_id'])
        .toSet();

    final verificationIds = verifications
        .map((row) => row['reservation_id'])
        .toSet();

    // 7. Prepare digital receipts.
    final List<CustomerImpactTransaction> transactions = [];

    for (final reservation in reservations) {
      final reservationId = reservation['reservation_id'] as String;

      final listing = listingMap[reservation['listing_id']];
      final payment = paymentMap[reservationId];

      final totalPrice = (reservation['total_price'] as num).toDouble();

      final merchantId = listing?['merchant_id'];

      final transaction = CustomerImpactTransaction(
        reservationId: reservationId,

        foodName: listing?['food_name'] as String? ?? 'Unavailable food',

        merchantName: merchantNames[merchantId] ?? 'Merchant unavailable',

        quantity: (reservation['quantity'] as num).toInt(),

        totalPrice: totalPrice,

        originalPrice: (listing?['original_price'] as num?)?.toDouble(),

        paymentAmount: (payment?['amount'] as num?)?.toDouble(),

        paymentMethod:
            payment?['payment_method'] as String? ??
            (totalPrice == 0 ? 'Free Claim' : 'No payment recorded'),

        paymentStatus:
            payment?['payment_status'] as String? ??
            (totalPrice == 0 ? 'free' : 'unknown'),

        reservationStatus:
            reservation['reservation_status'] as String? ?? 'unknown',

        verificationStatus: verifiedIds.contains(reservationId)
            ? 'verified'
            : verificationIds.contains(reservationId)
            ? 'pending'
            : 'unknown',

        reservedAt: DateTime.parse(reservation['reserved_at'] as String)
            .toLocal(),
      );

      transactions.add(transaction);
    }

    // 8. Calculate actual customer impact.
    int mealsRescued = 0;
    double moneySaved = 0.0;

    for (final transaction in transactions) {
      if (transaction.isCollected) {
        mealsRescued += transaction.quantity;
        moneySaved += transaction.moneySaved;
      }
    }

    final co2AvoidedKg = mealsRescued * foodWeightPerMeal * co2PerKg;

    // 9. Return the complete customer report.
    return CustomerImpactData(
      mealsRescued: mealsRescued,
      moneySaved: moneySaved,
      co2AvoidedKg: co2AvoidedKg,
      transactions: transactions,
    );
  }
}
