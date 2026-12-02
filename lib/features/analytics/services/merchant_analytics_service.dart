
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../food_listing/models/food_listing.dart';
import '../models/merchant_analytics_data.dart';

class MerchantAnalyticsSummary {
  final int foodListed;
  final int collected;
  final int expiredRemaining;
  final double netSales;
  final int pendingReservations;
  final int cancelledReservations;
  final int freeListings;
  final Map<String, int> categoryBreakdown;

  // Additional analytics metrics.
  final int currentAvailablePortions;
  final int totalListedPortions;
  final int freeDonatedPortions;

  MerchantAnalyticsSummary({
    required this.foodListed,
    required this.collected,
    required this.expiredRemaining,
    required this.netSales,
    required this.pendingReservations,
    required this.cancelledReservations,
    required this.freeListings,
    required this.categoryBreakdown,
    required this.currentAvailablePortions,
    required this.totalListedPortions,
    required this.freeDonatedPortions,
  });

  // Getters compatible with the testing project UI.
  int get listingCount => foodListed;

  int get collectedPortions => collected;

  int get expiredAvailablePortions => expiredRemaining;

  int get pendingPickupPortions => pendingReservations;

  double get collectionRate {
    if (totalListedPortions == 0) return 0.0;

    return collected / totalListedPortions * 100;
  }

  double get expiryRate {
    if (totalListedPortions == 0) return 0.0;

    return expiredRemaining / totalListedPortions * 100;
  }
}
class MerchantAnalyticsService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Check whether a listing has expired.
  bool isListingExpired(FoodListing listing) {
    return listing.displayStatus == ListingStatus.expired;
  }

// Check whether food is currently available for reservation.
  bool isListingAvailable(FoodListing listing) {
    return listing.displayStatus == ListingStatus.active ||
        listing.displayStatus == ListingStatus.lowStock;
  }

  // Fetch the logged-in merchant's listings and reservations.
  Future<MerchantAnalyticsData> fetchAnalyticsData() async {
    final merchantId = _supabase.auth.currentUser?.id;

    if (merchantId == null) {
      throw Exception('No logged-in merchant found.');
    }

    // Fetch this merchant's food listings.
    final listingResponse = await _supabase
        .from('food_listings')
        .select()
        .eq('merchant_id', merchantId);

    // Store creation dates for the date filter.
    final Map<String, DateTime> listingCreatedDates = {};

    for (final row in listingResponse) {
      final listingId = row['listing_id']?.toString();

      final createdAt = DateTime.tryParse(
        row['created_at']?.toString() ?? '',
      );

      if (listingId != null && createdAt != null) {
        listingCreatedDates[listingId] = createdAt;
      }
    }

// Convert Supabase records into FoodListing objects.
    final listings = listingResponse
        .map((row) => FoodListing.fromMap(
      Map<String, dynamic>.from(row),
    ))
        .where((listing) =>
    listing.status != ListingStatus.deleted)
        .toList();

    if (listings.isEmpty) {
      return const MerchantAnalyticsData.empty();
    }

    // Get the listing IDs.
    final listingIds =
    listings.map((listing) => listing.listingId).toList();

    // Fetch reservations for these listings.
    final reservationResponse = await _supabase
        .from('reservations')
        .select()
        .inFilter('listing_id', listingIds);

    final reservations = reservationResponse
        .map((row) => MerchantReservation.fromMap(
      Map<String, dynamic>.from(row),
    ))
        .toList();

    return MerchantAnalyticsData(
      listings: listings,
      reservations: reservations,
      listingCreatedDates: listingCreatedDates,
    );
  }
  // Filter Analytics data by listing creation date and category.
  MerchantAnalyticsData filterData(
      MerchantAnalyticsData data, {
        DateTime? startDate,
        DateTime? endDate,
        String category = 'All Food Categories',
      }) {
    final filteredListings = data.listings.where((listing) {
      // Exclude deleted listings.
      if (listing.status == ListingStatus.deleted) {
        return false;
      }

      // Check food category.
      if (category != 'All Food Categories' &&
          listing.category.trim().toLowerCase() !=
              category.trim().toLowerCase()) {
        return false;
      }

      // Check listing creation date.
      final createdAt =
      data.getListingCreatedAt(listing.listingId);

      if (startDate != null || endDate != null) {
        if (createdAt == null) return false;
      }

      if (startDate != null &&
          createdAt!.isBefore(startDate)) {
        return false;
      }

      if (endDate != null &&
          createdAt!.isAfter(endDate)) {
        return false;
      }

      return true;
    }).toList();

    // Get IDs of listings matching the selected filters.
    final listingIds = filteredListings
        .map((listing) => listing.listingId)
        .toSet();

    // Keep reservations belonging to the selected listings.
    final filteredReservations =
    data.reservations.where((reservation) {
      return listingIds.contains(reservation.listingId);
    }).toList();

    return MerchantAnalyticsData(
      listings: filteredListings,
      reservations: filteredReservations,
      listingCreatedDates: data.listingCreatedDates,
    );
  }

  // Calculate the Merchant Analytics figures.

  MerchantAnalyticsSummary calculateSummary(
      MerchantAnalyticsData data,
      ) {
    // Exclude deleted listings.
    final validListings = data.listings
        .where((listing) =>
    listing.status != ListingStatus.deleted)
        .toList();

    // Map listings by their IDs.
    final listingMap = {
      for (final listing in validListings)
        listing.listingId: listing,
    };

    int collected = 0;
    int pendingReservations = 0;
    int cancelledReservations = 0;
    int expiredRemaining = 0;
    int currentAvailablePortions = 0;
    int freeDonatedPortions = 0;

    double netSales = 0;

    final Map<String, int> categoryBreakdown = {};

    // Calculate food listing metrics.
    for (final listing in validListings) {
      if (isListingExpired(listing)) {
        expiredRemaining += listing.quantityAvailable;
      } else if (isListingAvailable(listing)) {
        currentAvailablePortions += listing.quantityAvailable;
      }

      // Count listings by category.
      final category = listing.category;

      categoryBreakdown[category] =
          (categoryBreakdown[category] ?? 0) + 1;
    }

    // Calculate reservation metrics.
    for (final reservation in data.reservations) {
      final listing = listingMap[reservation.listingId];

      // Ignore reservations outside the selected listings.
      if (listing == null) continue;

      final isFree = listing.donation || listing.price <= 0;

      if (reservation.isCompleted) {
        collected += reservation.quantity;

        if (isFree) {
          freeDonatedPortions += reservation.quantity;
        }
      } else if (reservation.isAwaitingPickup) {
        pendingReservations += reservation.quantity;
      } else if (reservation.isCancelled) {
        cancelledReservations += reservation.quantity;
      }
    }

    // Count free food listings.
    final freeListings = validListings.where((listing) {
      return listing.donation || listing.price <= 0;
    }).length;

    // Reconstruct portions from available records.
    final totalListedPortions =
        collected +
            pendingReservations +
            currentAvailablePortions +
            expiredRemaining;

    return MerchantAnalyticsSummary(
      foodListed: validListings.length,
      collected: collected,
      expiredRemaining: expiredRemaining,
      netSales: netSales,
      pendingReservations: pendingReservations,
      cancelledReservations: cancelledReservations,
      freeListings: freeListings,
      categoryBreakdown: categoryBreakdown,
      currentAvailablePortions: currentAvailablePortions,
      totalListedPortions: totalListedPortions,
      freeDonatedPortions: freeDonatedPortions,
    );
  }

// Calculate food performance for each category.
  List<CategoryAnalytics> calculateCategoryBreakdown(
      MerchantAnalyticsData data,
      ) {
    final validListings = data.listings.where((listing) {
      return listing.status != ListingStatus.deleted;
    }).toList();

    final categories = validListings
        .map((listing) => listing.category)
        .toSet();

    final results = <CategoryAnalytics>[];

    for (final category in categories) {
      final categoryListings = validListings.where((listing) {
        return listing.category == category;
      }).toList();

      final listingIds = categoryListings
          .map((listing) => listing.listingId)
          .toSet();

      int collected = 0;
      int expired = 0;

      // Count completed reservation portions.
      for (final reservation in data.reservations) {
        if (listingIds.contains(reservation.listingId) &&
            reservation.status.toLowerCase() == 'completed') {
          collected += reservation.quantity;
        }
      }

      // Count remaining expired portions.
      for (final listing in categoryListings) {
        if (isListingExpired(listing)) {
          expired += listing.quantityAvailable;
        }
      }

      results.add(
        CategoryAnalytics(
          category: category,
          listingCount: categoryListings.length,
          collectedPortions: collected,
          expiredPortions: expired,
        ),
      );
    }

    results.sort((a, b) => a.category.compareTo(b.category));

    return results;
  }
  // Calculate customer demand by pickup time window.
  List<DemandWindowAnalytics> calculateDemandByTimeWindow(
      MerchantAnalyticsData data,
      ) {
    final windows = [
      '11:00–15:00 (Lunch)',
      '15:00–18:00 (Tea)',
      '18:00–20:00 (Dinner Peak)',
      '20:00+ (Late Night)',
    ];

    final reservedCounts = List<int>.filled(4, 0);
    final collectedCounts = List<int>.filled(4, 0);

    final listingsById = {
      for (final listing in data.listings)
        if (listing.status != ListingStatus.deleted)
          listing.listingId: listing,
    };

    for (final reservation in data.reservations) {
      // Only valid reservations count towards demand.
      if (!reservation.isCompleted &&
          !reservation.isAwaitingPickup) {
        continue;
      }

      final listing = listingsById[reservation.listingId];

      if (listing == null) {
        continue;
      }

      // Use the food listing's scheduled pickup start time.
      final hour = listing.pickupStart.toLocal().hour;

      int windowIndex;

      if (hour >= 11 && hour < 15) {
        windowIndex = 0;
      } else if (hour >= 15 && hour < 18) {
        windowIndex = 1;
      } else if (hour >= 18 && hour < 20) {
        windowIndex = 2;
      } else if (hour >= 20) {
        windowIndex = 3;
      } else {
        // Pickup times before 11 AM are outside these windows.
        continue;
      }

      reservedCounts[windowIndex] += reservation.quantity;

      if (reservation.isCompleted) {
        collectedCounts[windowIndex] += reservation.quantity;
      }
    }

    return List.generate(
      windows.length,
          (index) => DemandWindowAnalytics(
        timeWindow: windows[index],
        reservedPortions: reservedCounts[index],
        collectedPortions: collectedCounts[index],
      ),
    );
  }
}
