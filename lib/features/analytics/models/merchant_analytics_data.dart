import '../../food_listing/models/food_listing.dart';

// Reservation data used by Merchant Analytics.
class MerchantReservation {
  final String reservationId;
  final String listingId;
  final String customerId;
  final int quantity;
  final double totalPrice;
  final String status;
  final DateTime? reservedAt;

  const MerchantReservation({
    required this.reservationId,
    required this.listingId,
    required this.customerId,
    required this.quantity,
    required this.totalPrice,
    required this.status,
    this.reservedAt,
  });

  // Reservation status helpers.
  bool get isCompleted => status.toLowerCase() == 'completed';

  bool get isCancelled => status.toLowerCase() == 'cancelled';

  bool get isPending => status.toLowerCase() == 'pending';

  bool get isConfirmed => status.toLowerCase() == 'confirmed';

  bool get isAwaitingPickup => isPending || isConfirmed;

  // Convert Supabase records into Dart objects.
  factory MerchantReservation.fromMap(
      Map<String, dynamic> map,
      ) {
    return MerchantReservation(
      reservationId:
      map['reservation_id']?.toString() ?? '',
      listingId:
      map['listing_id']?.toString() ?? '',
      customerId:
      map['customer_id']?.toString() ?? '',
      quantity:
      (map['quantity'] as num?)?.toInt() ?? 0,
      totalPrice:
      (map['total_price'] as num?)?.toDouble() ?? 0.0,
      status:
      map['reservation_status']?.toString() ?? 'unknown',
      reservedAt: map['reserved_at'] == null
          ? null
          : DateTime.tryParse(
        map['reserved_at'].toString(),
      ),
    );
  }
}

// All data fetched for the logged-in merchant.
class MerchantAnalyticsData {
  final List<FoodListing> listings;
  final List<MerchantReservation> reservations;

  // Store listing creation dates separately.
  final Map<String, DateTime> listingCreatedDates;

  const MerchantAnalyticsData({
    required this.listings,
    required this.reservations,
    this.listingCreatedDates = const {},
  });

  const MerchantAnalyticsData.empty()
      : listings = const [],
        reservations = const [],
        listingCreatedDates = const {};

  DateTime? getListingCreatedAt(String listingId) {
    return listingCreatedDates[listingId];
  }
}

// Food Performance by Category.
class CategoryAnalytics {
  final String category;
  final int listingCount;
  final int collectedPortions;
  final int expiredPortions;

  const CategoryAnalytics({
    required this.category,
    required this.listingCount,
    required this.collectedPortions,
    required this.expiredPortions,
  });
}

// User Demand Pattern by pickup time.
class DemandWindowAnalytics {
  final String timeWindow;
  final int reservedPortions;
  final int collectedPortions;

  const DemandWindowAnalytics({
    required this.timeWindow,
    required this.reservedPortions,
    required this.collectedPortions,
  });
}