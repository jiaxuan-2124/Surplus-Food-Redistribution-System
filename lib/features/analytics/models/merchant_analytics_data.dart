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

  bool get isExpired => status.toLowerCase() == 'expired';

  bool get isMissed => status.toLowerCase() == 'missed';

  // Identify confirmed free reservations, including missed pickups.
  bool get isFreeReservation =>
      totalPrice == 0 &&
          (isConfirmed || isCompleted || isMissed);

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

// Payment data used by Merchant Analytics.
class MerchantPayment {
  final String paymentId;
  final String reservationId;
  final String paymentMethod;
  final String transactionReference;
  final double amount;
  final String status;
  final DateTime? paidAt;

  const MerchantPayment({
    required this.paymentId,
    required this.reservationId,
    required this.paymentMethod,
    required this.transactionReference,
    required this.amount,
    required this.status,
    this.paidAt,
  });

  // Payment status helpers.
  bool get isPaid =>
      status.toLowerCase() == 'paid';

  bool get isRefunded =>
      status.toLowerCase() == 'refunded';

  bool get isPending =>
      status.toLowerCase() == 'pending';

  bool get isFailed =>
      status.toLowerCase() == 'failed';

  // Group payment methods into main channels.
  String get paymentChannel {
    final method = paymentMethod.toLowerCase();

    if (method.contains('fpx')) {
      return 'FPX Online Banking';
    }

    if (method.contains('card')) {
      return 'Debit / Credit Card';
    }

    if (method.contains('wallet')) {
      return 'e-Wallet';
    }

    return 'Other';
  }

  // Convert Supabase records into Dart objects.
  factory MerchantPayment.fromMap(
      Map<String, dynamic> map,
      ) {
    return MerchantPayment(
      paymentId:
      map['payment_id']?.toString() ?? '',
      reservationId:
      map['reservation_id']?.toString() ?? '',
      paymentMethod:
      map['payment_method']?.toString() ?? 'Unknown',
      transactionReference:
      map['transaction_reference']?.toString() ?? '',
      amount:
      (map['amount'] as num?)?.toDouble() ?? 0.0,
      status:
      map['payment_status']?.toString() ?? 'unknown',
      paidAt: map['paid_at'] == null
          ? null
          : DateTime.tryParse(
        map['paid_at'].toString(),
      ),
    );
  }
}

// Pickup verification data used by Merchant Analytics.
class MerchantPickupVerification {
  final String verificationId;
  final String reservationId;
  final String status;
  final DateTime? verifiedAt;

  const MerchantPickupVerification({
    required this.verificationId,
    required this.reservationId,
    required this.status,
    this.verifiedAt,
  });

  // Verification status helpers.
  bool get isVerified =>
      status.toLowerCase() == 'verified';

  bool get isPending =>
      status.toLowerCase() == 'pending';

  // Convert Supabase records into Dart objects.
  factory MerchantPickupVerification.fromMap(
      Map<String, dynamic> map,
      ) {
    return MerchantPickupVerification(
      verificationId:
      map['verification_id']?.toString() ?? '',
      reservationId:
      map['reservation_id']?.toString() ?? '',
      status:
      map['verification_status']?.toString() ?? 'unknown',
      verifiedAt: map['verified_at'] == null
          ? null
          : DateTime.tryParse(
        map['verified_at'].toString(),
      ),
    );
  }
}

// All data fetched for the logged-in merchant.
class MerchantAnalyticsData {
  final List<FoodListing> listings;
  final List<MerchantReservation> reservations;
  final List<MerchantPayment> payments;
  final List<MerchantPickupVerification> verifications;
  // Selected reporting period.
  final DateTime? startDate;
  final DateTime? endDate;

  // Store listing creation dates separately.
  final Map<String, DateTime> listingCreatedDates;

  const MerchantAnalyticsData({
    this.startDate,
    this.endDate,
    required this.listings,
    required this.reservations,
    this.payments = const [],
    this.verifications = const [],
    this.listingCreatedDates = const {},
  });

  const MerchantAnalyticsData.empty()
      :
        startDate = null,
        endDate = null,
        listings = const [],
        reservations = const [],
        payments = const [],
        verifications = const [],
        listingCreatedDates = const {};

  // Find the creation date of a food listing.
  DateTime? getListingCreatedAt(String listingId) {
    return listingCreatedDates[listingId];
  }

  // Find payment information for a reservation.
  MerchantPayment? getPayment(String reservationId) {
    for (final payment in payments) {
      if (payment.reservationId == reservationId) {
        return payment;
      }
    }

    return null;
  }

  // Find pickup verification for a reservation.
  MerchantPickupVerification? getVerification(
      String reservationId,
      ) {
    for (final verification in verifications) {
      if (verification.reservationId == reservationId) {
        return verification;
      }
    }

    return null;
  }
  // Check whether a date belongs to the selected period.
  bool isWithinPeriod(DateTime? date) {
    // All Time filter.
    if (startDate == null && endDate == null) {
      return true;
    }

    // Missing date.
    if (date == null) {
      return false;
    }

    final localDate = date.toLocal();

    if (startDate != null &&
        localDate.isBefore(startDate!.toLocal())) {
      return false;
    }

    if (endDate != null &&
        localDate.isAfter(endDate!.toLocal())) {
      return false;
    }

    return true;
  }
  List<FoodListing> get periodListings {
    return listings.where((listing) {
      return isWithinPeriod(
        getListingCreatedAt(listing.listingId),
      );
    }).toList();
  }
  List<MerchantReservation> get periodReservations {
    return reservations.where((reservation) {
      return isWithinPeriod(reservation.reservedAt);
    }).toList();
  }
  List<MerchantPayment> get periodPayments {
    return payments.where((payment) {
      return isWithinPeriod(payment.paidAt);
    }).toList();
  }
  List<MerchantReservation> get periodCollections {
    final verifiedReservationIds = verifications
        .where((verification) {
      return verification.isVerified &&
          isWithinPeriod(verification.verifiedAt);
    })
        .map((verification) => verification.reservationId)
        .toSet();

    return reservations.where((reservation) {
      return reservation.isCompleted &&
          verifiedReservationIds.contains(
            reservation.reservationId,
          );
    }).toList();
  }
}

// Food Performance by Category.
class CategoryAnalytics {
  final String category;
  final int listingCount;
  final int collectedPortions;
  final int expiredPortions;
  final int activePendingPortions;

  const CategoryAnalytics({
    required this.category,
    required this.listingCount,
    required this.collectedPortions,
    required this.expiredPortions,
    this.activePendingPortions = 0,
  });
  int get totalListedPortions =>
      collectedPortions +
          expiredPortions +
          activePendingPortions;

  double get collectionRate =>
      totalListedPortions == 0
          ? 0.0
          : collectedPortions / totalListedPortions * 100;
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

// Payment Channel Summary.
class PaymentChannelAnalytics {
  final String channel;
  final int paidTransactions;
  final int refundedTransactions;
  final double paidAmount;
  final double refundedAmount;

  const PaymentChannelAnalytics({
    required this.channel,
    required this.paidTransactions,
    required this.refundedTransactions,
    required this.paidAmount,
    required this.refundedAmount,
  });

  double get grossAmount =>
      paidAmount + refundedAmount;

  double get netAmount =>
      paidAmount;
}

// Financial summary for Merchant Analytics.
class MerchantFinancialSummary {
  final double grossSales;
  final double refundedAmount;
  final double netSales;

  final int paidTransactions;
  final int refundedTransactions;
  final int pendingTransactions;
  final int failedTransactions;
  final int freeClaims;

  const MerchantFinancialSummary({
    required this.grossSales, //Total successful sales before refunds
    required this.refundedAmount, //Total refunded amount
    required this.netSales, //Sales after refunds
    required this.paidTransactions, //Number of currently paid transactions
    required this.refundedTransactions, //Number of refunded transactions
    required this.pendingTransactions, //Number of pending payment records
    required this.failedTransactions, //	Number of failed payment records
    required this.freeClaims, //Number of confirmed or completed free reservations
  });
}