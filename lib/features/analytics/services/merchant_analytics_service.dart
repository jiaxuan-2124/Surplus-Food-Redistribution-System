import 'package:supabase_flutter/supabase_flutter.dart';

class MerchantAnalyticsData {
  final List<Map<String, dynamic>> listings;
  final List<Map<String, dynamic>> reservations;

  MerchantAnalyticsData({
    required this.listings,
    required this.reservations,
  });
}

class MerchantAnalyticsSummary {
  final int foodListed;
  final int collected;
  final int expiredRemaining;
  final double netSales;
  final int pendingReservations;
  final int cancelledReservations;
  final int freeListings;
  final Map<String, int> categoryBreakdown;

  MerchantAnalyticsSummary({
    required this.foodListed,
    required this.collected,
    required this.expiredRemaining,
    required this.netSales,
    required this.pendingReservations,
    required this.cancelledReservations,
    required this.freeListings,
    required this.categoryBreakdown,
  });
}

class MerchantAnalyticsService {
  final SupabaseClient _supabase = Supabase.instance.client;

  /// Fetch the logged-in merchant's listings and related reservations.
  Future<MerchantAnalyticsData> fetchAnalyticsData() async {
    final merchantId = _supabase.auth.currentUser?.id;

    if (merchantId == null) {
      throw Exception('No logged-in merchant found.');
    }

    final listingResponse = await _supabase
        .from('food_listings')
        .select()
        .eq('merchant_id', merchantId);

    final listings = List<Map<String, dynamic>>.from(listingResponse);

    if (listings.isEmpty) {
      return MerchantAnalyticsData(
        listings: [],
        reservations: [],
      );
    }

    final listingIds = listings
        .map((listing) => listing['listing_id'].toString())
        .toList();

    final reservationResponse = await _supabase
        .from('reservations')
        .select()
        .inFilter('listing_id', listingIds);

    final reservations =
    List<Map<String, dynamic>>.from(reservationResponse);

    return MerchantAnalyticsData(
      listings: listings,
      reservations: reservations,
    );
  }

  /// Calculate the Merchant Analytics figures.
  MerchantAnalyticsSummary calculateSummary(
      MerchantAnalyticsData data,
      ) {
    // Exclude deleted listings from the report.
    final validListings = data.listings.where((listing) {
      return listing['listing_status'] != 'deleted';
    }).toList();

    int collected = 0;
    int pendingReservations = 0;
    int cancelledReservations = 0;
    double netSales = 0;

    for (final reservation in data.reservations) {
      final status =
      reservation['reservation_status']?.toString().toLowerCase();

      final quantity =
          (reservation['quantity'] as num?)?.toInt() ?? 0;

      final totalPrice =
          (reservation['total_price'] as num?)?.toDouble() ?? 0.0;

      if (status == 'completed') {
        collected += quantity;
        netSales += totalPrice;
      } else if (status == 'pending') {
        pendingReservations += quantity;
      } else if (status == 'cancelled') {
        cancelledReservations += quantity;
      }
    }

    // Sum the remaining quantity of expired listings.
    int expiredRemaining = 0;

    for (final listing in validListings) {
      if (listing['listing_status'] == 'expired') {
        expiredRemaining +=
            (listing['quantity_available'] as num?)?.toInt() ?? 0;
      }
    }

    // Count listings by food category.
    final Map<String, int> categoryBreakdown = {};

    for (final listing in validListings) {
      final category =
          listing['category']?.toString() ?? 'Uncategorized';

      categoryBreakdown[category] =
          (categoryBreakdown[category] ?? 0) + 1;
    }

    // Count free or donation listings.
    final freeListings = validListings.where((listing) {
      final donation = listing['donation'] == true;
      final price = (listing['price'] as num?)?.toDouble() ?? 0.0;

      return donation || price == 0;
    }).length;

    return MerchantAnalyticsSummary(
      foodListed: validListings.length,
      collected: collected,
      expiredRemaining: expiredRemaining,
      netSales: netSales,
      pendingReservations: pendingReservations,
      cancelledReservations: cancelledReservations,
      freeListings: freeListings,
      categoryBreakdown: categoryBreakdown,
    );
  }
}