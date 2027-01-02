const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

/// One row of public.reservations, plus a few fields of its food listing.
class Reservation {
  final String reservationId;
  final String listingId;
  final int quantity;
  final double totalPrice;

  /// 'pending', 'confirmed', 'completed' or 'cancelled' (set by the database).
  final String status;
  final DateTime reservedAt;

  // From the joined food_listings row (null if the listing is not visible).
  final String? foodName;
  final String? imageUrl;
  final String? merchantId;
  final DateTime? pickupStart;
  final DateTime? pickupEnd;

  /// Business name of the merchant (null if the customer cannot read it).
  final String? merchantName;

  /// Message from the system, e.g. the merchant changed the pickup time or the
  /// reservation expired (column reservations.notice, null when none).
  final String? notice;

  const Reservation({
    required this.reservationId,
    required this.listingId,
    required this.quantity,
    required this.totalPrice,
    required this.status,
    required this.reservedAt,
    this.foodName,
    this.imageUrl,
    this.merchantId,
    this.merchantName,
    this.pickupStart,
    this.pickupEnd,
    this.notice,
  });

  factory Reservation.fromMap(
    Map<String, dynamic> m, {
    Map<String, String> merchantNames = const {},
  }) {
    final l = m['food_listings'];
    final listing =
        l is Map ? Map<String, dynamic>.from(l) : <String, dynamic>{};

    DateTime? time(dynamic v) =>
        v == null ? null : DateTime.parse(v.toString()).toLocal();

    final merchantId = listing['merchant_id']?.toString();
    final noticeText = m['notice']?.toString().trim();

    return Reservation(
      reservationId: m['reservation_id'].toString(),
      listingId: m['listing_id'].toString(),
      quantity: (m['quantity'] as num).toInt(),
      totalPrice: (m['total_price'] as num).toDouble(),
      status: (m['reservation_status'] ?? 'pending').toString(),
      reservedAt: DateTime.parse(m['reserved_at'].toString()).toLocal(),
      foodName: listing['food_name'] as String?,
      imageUrl: listing['image_url'] as String?,
      merchantId: merchantId,
      merchantName: merchantId == null ? null : merchantNames[merchantId],
      pickupStart: time(listing['pick_up_start_time']),
      pickupEnd: time(listing['pick_up_end_time']),
      notice: (noticeText == null || noticeText.isEmpty) ? null : noticeText,
    );
  }

  /// Short code shown on the pass, e.g. "SFRS-18B6C3".
  /// Display only: the QR token itself is made by the QR module.
  String get passCode =>
      'SFRS-${reservationId.replaceAll('-', '').substring(0, 6).toUpperCase()}';

  bool get isPickupOver =>
      pickupEnd != null && DateTime.now().isAfter(pickupEnd!);

  /// The food listing was deleted or cannot be read, so nothing can be
  /// collected. Such a pass is moved to History as 'Expired'.
  bool get listingMissing => foodName == null;

  /// The customer has this long to pay after reserving.
  // DEMO value: 30 seconds. Real value: Duration(minutes: 10).
  // Also change payment_window() in the database (07_payment_timer_and_release.sql).
  static const paymentWindow = Duration(seconds: 30);

  /// e.g. "20 seconds" or "10 minutes" (used in the cancellation policy).
  static String get paymentWindowLabel {
    final s = paymentWindow.inSeconds;
    if (s < 60) return '$s seconds';
    final m = (s / 60).round();
    return m == 1 ? '1 minute' : '$m minutes';
  }

  DateTime get paymentDeadline => reservedAt.add(paymentWindow);

  /// Reserved but not paid yet, and still inside the payment time.
  /// Shown as a "Complete your payment" bar, NOT as a pass.
  bool get isAwaitingPayment =>
      status == 'pending' &&
      !isPickupOver &&
      !listingMissing &&
      DateTime.now().isBefore(paymentDeadline);

  /// e.g. "8 min left" or "Less than 1 min left".
  String get timeLeftLabel {
    final secs = paymentDeadline.difference(DateTime.now()).inSeconds;
    if (secs <= 0) return 'Time is up';
    if (secs < 60) return '$secs sec left';
    return '${(secs / 60).ceil()} min left';
  }

  /// A real pass: paid ('confirmed'), pickup window not ended. These go in the
  /// "Active Passes" tab. Unpaid ('pending') reservations are not passes.
  bool get isActive =>
      status == 'confirmed' && !isPickupOver && !listingMissing;

  /// Shown in the History tab: collected, paid but missed, or cancelled /
  /// expired by the system with a notice for the customer. Reservations the
  /// customer cancelled themselves, or unpaid ones, are not listed.
  bool get inHistory =>
      status == 'completed' ||
      status == 'expired' ||
      status == 'missed' ||
      // Unpaid and out of time: shown as Expired at once, without waiting for
      // the database job to change the status.
      (status == 'pending' && !isAwaitingPayment) ||
      (status == 'confirmed' && (isPickupOver || listingMissing)) ||
      (status == 'cancelled' && notice != null);

  /// Free food (RM0): nothing to pay, so it is 'confirmed' right away.
  bool get isFree => totalPrice == 0;

  /// Customer can cancel only while it is unpaid (still inside payment time).
  bool get canCancel => isAwaitingPayment;

  /// A free pass can be cancelled by the customer (nothing was paid).
  /// A paid pass cannot.
  bool get canCancelPass =>
      isFree &&
      status == 'confirmed' &&
      !isPickupOver &&
      !listingMissing;

  /// True when the pickup starts today (used to group "Today" / "Upcoming").
  bool get isPickupToday {
    final s = pickupStart;
    if (s == null) return false;
    final n = DateTime.now();
    return s.year == n.year && s.month == n.month && s.day == n.day;
  }

  /// After the pickup window ends: a pending one is 'expired',
  /// a confirmed one that was never collected is 'missed'.
  String get displayStatus {
    // Unpaid and out of time (payment time or pickup time is over).
    if (status == 'pending' && !isAwaitingPayment) return 'expired';
    if (isPickupOver || listingMissing) {
      if (status == 'pending') return 'expired';
      if (status == 'confirmed') return 'missed';
    }
    return status;
  }

  /// A paid pass that can still be refunded (not collected, pickup not over).
  bool get canRefund => !isFree && status == 'confirmed' && isActive;

  /// Cancelled by a refund (the database sets a refund notice).
  bool get isRefunded =>
      status == 'cancelled' &&
      (notice?.toLowerCase().contains('refund') ?? false);

  String get statusLabel => switch (displayStatus) {
        'pending' => 'Pending',
        'confirmed' => 'Confirmed',
        'completed' => 'Collected',
        'cancelled' => isRefunded ? 'Refunded' : 'Cancelled',
        'expired' => 'Expired',
        'missed' => 'Missed',
        _ => displayStatus,
      };

  String get priceLabel =>
      totalPrice == 0 ? 'FREE' : 'RM${totalPrice.toStringAsFixed(2)}';

  String get portionsLabel => '$quantity portion${quantity == 1 ? '' : 's'}';

  /// Derived from the status: payment sets 'confirmed', so confirmed and
  /// completed reservations are paid.
  String get paymentLabel => isFree
      ? 'Free'
      : isRefunded
          ? 'Refunded'
          : (status == 'confirmed' ||
                  status == 'completed' ||
                  status == 'missed')
          ? 'Paid'
          : 'Unpaid';

  static String _hm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  /// e.g. "Today, 20:30 - 21:45" or "21 Nov, 18:00 - 19:30"
  String get pickupLabel {
    if (pickupStart == null || pickupEnd == null) return 'Pickup time unavailable';
    final s = pickupStart!;
    final e = pickupEnd!;
    final n = DateTime.now();
    final isToday = s.year == n.year && s.month == n.month && s.day == n.day;
    final day = isToday ? 'Today' : '${s.day} ${_months[s.month - 1]}';
    return '$day, ${_hm(s)} - ${_hm(e)}';
  }

  /// Which History group this pass belongs to, by the day it was reserved:
  /// 'Today', 'Past 7 days' or 'Older' (older ones are not shown in the app,
  /// but stay in the database).
  String get historyGroup {
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final day = DateTime(reservedAt.year, reservedAt.month, reservedAt.day);
    final diff = today.difference(day).inDays;
    if (diff <= 0) return 'Today';
    if (diff <= 7) return 'Past 7 days';
    return 'Older';
  }

  /// e.g. "25 Nov, 22:10"
  String get reservedLabel =>
      '${reservedAt.day} ${_months[reservedAt.month - 1]}, ${_hm(reservedAt)}';
}