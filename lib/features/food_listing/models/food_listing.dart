enum ListingStatus { pending, active, lowStock, soldOut, rejected, deleted, expired }

ListingStatus statusFromDb(String s) => switch (s) {
  'low_stock' => ListingStatus.lowStock,
  'sold_out' => ListingStatus.soldOut,
  _ => ListingStatus.values.byName(s),
};

String statusToDb(ListingStatus s) => switch (s) {
  ListingStatus.lowStock => 'low_stock',
  ListingStatus.soldOut => 'sold_out',
  _ => s.name,
};

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

class Campus {
  static const induk = 'induk';
  static const teknologi = 'teknologi';

  static String label(String c) => c == teknologi
      ? 'UTeM Kampus Teknologi, Ayer Keroh'
      : 'UTeM Kampus Induk, Durian Tunggal';

  static String shortLabel(String c) =>
      c == teknologi ? 'Kampus Teknologi' : 'Kampus Induk';
}

class FoodListing {
  static const int minPortions = 1;
  static const int maxPortions = 100;

  static const String portionLimitMessage =
      'Merchants can only post food between $minPortions to $maxPortions portions.';

  final String listingId, merchantId, foodName, category;
  final String? description, imageUrl;
  final double price;
  final double? originalPrice;
  final int quantityAvailable;
  final bool donation;
  final DateTime pickupStart, pickupEnd, expiryDate;
  final ListingStatus status;
  final String campus;
  final bool halal;
  final String? pickupLocation;
  final DateTime? createdAt; // set by the database

  FoodListing({
    this.listingId = '',
    required this.merchantId,
    required this.foodName,
    required this.category,
    this.description,
    this.imageUrl,
    required this.price,
    this.originalPrice,
    required this.quantityAvailable,
    this.donation = false,
    required this.pickupStart,
    required this.pickupEnd,
    DateTime? expiryDate,
    this.status = ListingStatus.active,
    this.campus = Campus.induk,
    this.halal = false,
    this.pickupLocation,
    this.createdAt,
  }) : expiryDate = expiryDate ?? pickupEnd;

  bool get isFree => donation || price == 0;
  bool get isExpired => DateTime.now().isAfter(pickupEnd);

  ListingStatus get displayStatus {
    final live = status == ListingStatus.active ||
        status == ListingStatus.lowStock ||
        status == ListingStatus.soldOut;
    return (live && isExpired) ? ListingStatus.expired : status;
  }

  bool get hasDiscount => originalPrice != null && originalPrice! > price;
  int get discountPercent => hasDiscount
      ? (((originalPrice! - price) / originalPrice!) * 100).round()
      : 0;

  String get priceLabel => isFree ? 'FREE' : 'RM${price.toStringAsFixed(2)}';
  String get originalPriceLabel =>
      originalPrice == null ? '' : 'RM${originalPrice!.toStringAsFixed(2)}';

  String get addedLabel {
    final d = createdAt;
    if (d == null) return 'Date added unknown';
    final time =
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return 'Added ${d.day} ${_months[d.month - 1]} ${d.year}, $time';
  }

  String get pickupDayLabel {
    final n = DateTime.now();
    final isToday = pickupStart.year == n.year &&
        pickupStart.month == n.month &&
        pickupStart.day == n.day;
    return isToday ? 'Today' : '${pickupStart.day} ${_months[pickupStart.month - 1]}';
  }

  String get pickupTimeRange {
    String t(DateTime d) =>
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return '${t(pickupStart)} - ${t(pickupEnd)}';
  }

  String get pickupLabel => '$pickupDayLabel, $pickupTimeRange';

  factory FoodListing.fromMap(Map<String, dynamic> m) => FoodListing(
    listingId: m['listing_id'],
    merchantId: m['merchant_id'],
    foodName: m['food_name'],
    category: m['category'],
    description: m['description'],
    imageUrl: m['image_url'],
    price: (m['price'] as num).toDouble(),
    originalPrice: (m['original_price'] as num?)?.toDouble(),
    quantityAvailable: m['quantity_available'],
    donation: m['donation'] ?? false,
    pickupStart: DateTime.parse(m['pick_up_start_time']).toLocal(),
    pickupEnd: DateTime.parse(m['pick_up_end_time']).toLocal(),
    expiryDate: DateTime.parse(m['expiry_date']).toLocal(),
    status: statusFromDb(m['listing_status']),
    campus: m['campus'] ?? Campus.induk,
    halal: m['halal'] ?? false,
    pickupLocation: m['pickup_location'],
    createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '')?.toLocal(),
  );

  Map<String, dynamic> toInsertMap() => {
    'merchant_id': merchantId,
    'food_name': foodName,
    'category': category,
    'description': description,
    'image_url': imageUrl,
    'price': price,
    'original_price': originalPrice,
    'quantity_available': quantityAvailable,
    'donation': donation,
    'pick_up_start_time': pickupStart.toUtc().toIso8601String(),
    'pick_up_end_time': pickupEnd.toUtc().toIso8601String(),
    'expiry_date': expiryDate.toUtc().toIso8601String(),
    'pickup_location': pickupLocation,
  };

  Map<String, dynamic> toUpdateMap() => {
    'food_name': foodName,
    'category': category,
    'description': description,
    'image_url': imageUrl,
    'price': price,
    'original_price': originalPrice,
    'quantity_available': quantityAvailable,
    'donation': donation,
    'pick_up_start_time': pickupStart.toUtc().toIso8601String(),
    'pick_up_end_time': pickupEnd.toUtc().toIso8601String(),
    'expiry_date': pickupEnd.toUtc().toIso8601String(),
    'pickup_location': pickupLocation,
  };
}