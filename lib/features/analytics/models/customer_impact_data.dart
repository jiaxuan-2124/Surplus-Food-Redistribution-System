class CustomerImpactData {
  final int mealsRescued;
  final double moneySaved;
  final double totalSpent;
  final List<CustomerImpactTransaction> transactions;

  const CustomerImpactData({
    required this.mealsRescued,
    required this.moneySaved,
    required this.totalSpent,
    required this.transactions,
  });

  int get transactionCount => transactions.length;

  factory CustomerImpactData.empty() {
    return const CustomerImpactData(
      mealsRescued: 0,
      moneySaved: 0.0,
      totalSpent: 0.0,
      transactions: [],
    );
  }
}

class CustomerImpactTransaction {
  final String reservationId;
  final String foodName;
  final String merchantName;
  final int quantity;
  final double totalPrice;
  final double? originalPrice;
  final double? paymentAmount;
  final String paymentMethod;
  final String paymentStatus;
  final String reservationStatus;
  final String verificationStatus;
  final DateTime reservedAt;

  const CustomerImpactTransaction({
    required this.reservationId,
    required this.foodName,
    required this.merchantName,
    required this.quantity,
    required this.totalPrice,
    required this.originalPrice,
    required this.paymentAmount,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.reservationStatus,
    required this.verificationStatus,
    required this.reservedAt,
  });

  bool get isCollected =>
      reservationStatus.toLowerCase() == 'completed' &&
      verificationStatus.toLowerCase() == 'verified';

  bool get isFree => totalPrice == 0;

  double get totalSpent {
    if (!isCollected || isFree) {
      return 0.0;
    }

    if (paymentStatus.toLowerCase() != 'paid' || paymentAmount == null) {
      return 0.0;
    }

    return paymentAmount!;
  }

  double get moneySaved {
    if (!isCollected || originalPrice == null) {
      return 0.0;
    }

    if (!isFree &&
        (paymentStatus.toLowerCase() != 'paid' || paymentAmount == null)) {
      return 0.0;
    }

    final originalTotal = originalPrice! * quantity;
    final amountPaid = isFree ? 0.0 : paymentAmount!;
    final savings = originalTotal - amountPaid;

    return savings > 0 ? savings : 0.0;
  }

  String get displayStatus {
    switch (reservationStatus.toLowerCase()) {
      case 'completed':
        return isCollected ? 'Collected' : 'Awaiting Verification';
      case 'confirmed':
        return 'Reserved';
      case 'pending':
        return 'Pending';
      case 'cancelled':
        return 'Cancelled';
      case 'expired':
        return 'Expired';
      case 'missed':
        return 'Missed Pickup';
      default:
        return 'Unknown';
    }
  }

  String get displayPrice {
    if (isFree) {
      return 'FREE';
    }

    return 'RM ${totalPrice.toStringAsFixed(2)}';
  }
}
