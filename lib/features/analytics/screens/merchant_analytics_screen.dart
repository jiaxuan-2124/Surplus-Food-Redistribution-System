import 'package:flutter/material.dart';
import '../models/merchant_analytics_data.dart';
import '../services/merchant_analytics_service.dart';
import '../../food_listing/models/food_listing.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:file_saver/file_saver.dart';

// Screen and State
class MerchantAnalyticsScreen extends StatefulWidget {
  final bool isActive;

  const MerchantAnalyticsScreen({
    super.key,
    this.isActive = false,
  });

  @override
  State<MerchantAnalyticsScreen> createState() =>
      _MerchantAnalyticsScreenState();
}

class _MerchantAnalyticsScreenState
    extends State<MerchantAnalyticsScreen>
    with SingleTickerProviderStateMixin {

  final MerchantAnalyticsService _analyticsService =
  MerchantAnalyticsService();

  late Future<MerchantAnalyticsData> _analyticsFuture;
  late MerchantAnalyticsSummary _summary;
  late TabController _tabController;

  // Store the currently filtered merchant data.
  late MerchantAnalyticsData _filteredData;

// Food performance by category.
  List<CategoryAnalytics> get _categoryBreakdown {
    return _analyticsService.calculateCategoryBreakdown(
      _filteredData,
    );
  }

// Customer demand by pickup time window.
  List<DemandWindowAnalytics> get _demandByTimeWindow {
    return _analyticsService.calculateDemandByTimeWindow(
      _filteredData,
    );
  }

  // Selected filters.
  String _selectedDate = 'Last 30 Days';
  String _selectedCategory = 'All Food Categories';
  String _selectedPayment = 'All';

  final List<String> _dateOptions = [
    'Today',
    'Last 7 Days',
    'Last 30 Days',
    'All Time',
  ];

  final List<String> _categories = [
    'All Food Categories',
    'Cooked Meals & Rice',
    'Bakery & Pastry',
    'Snacks & Bites',
  ];

  // SecondPlate UI colors.
  static const Color primaryGreen = Color(0xFF009B70);
  static const Color darkGreen = Color(0xFF065F46);
  static const Color lightGreen = Color(0xFFECFDF5);
  static const Color backgroundColor = Color(0xFFF7F9FC);
  static const Color textColor = Color(0xFF111827);
  static const Color secondaryText = Color(0xFF6B7280);
  static const Color borderColor = Color(0xFFE2E8F0);

  @override
  void initState() {
    super.initState();

    _tabController = TabController(
      length: 3,
      vsync: this,
    );

    _tabController.addListener(_onTabChanged);

    _loadAnalytics();
  }
  @override
  void didUpdateWidget(
      covariant MerchantAnalyticsScreen oldWidget,
      ) {
    super.didUpdateWidget(oldWidget);

    // Refresh when the merchant returns to Insight.
    if (widget.isActive && !oldWidget.isActive) {
      _refreshAnalytics();
    }
  }

  void _onTabChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  // Fetch actual Supabase data.
  void _loadAnalytics() {
    _analyticsFuture =
        _analyticsService.fetchAnalyticsData();
  }

  // Refresh actual Supabase data.
  Future<void> _refreshAnalytics() async {
    if (!mounted) return;

    setState(() {
      _loadAnalytics();
    });

    try {
      await _analyticsFuture;
    } catch (_) {
      // FutureBuilder will display the error.
    }
  }

  // Date filter start date.
  DateTime? _getStartDate() {
    final now = DateTime.now();

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    switch (_selectedDate) {
      case 'Today':
        return today;

      case 'Last 7 Days':
        return today.subtract(
          const Duration(days: 6),
        );

      case 'Last 30 Days':
        return today.subtract(
          const Duration(days: 29),
        );

      default:
        return null;
    }
  }

  // Date filter end date.
  DateTime? _getEndDate() {
    if (_selectedDate == 'All Time') {
      return null;
    }

    return DateTime.now();
  }

  // Filter actual merchant data.
  MerchantAnalyticsData _getFilteredData(
      MerchantAnalyticsData data,
      ) {
    return _analyticsService.filterData(
      data,
      startDate: _getStartDate(),
      endDate: _getEndDate(),
      category: _selectedCategory,
    );
  }

  // Common style for dashboard cards.
  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(
        color: borderColor,
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.03),
          blurRadius: 8,
          offset: const Offset(0, 3),
        ),
      ],
    );
  }

  // Common section title.
  Widget _sectionTitle(
      String title, {
        String? subtitle,
      }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),

        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              color: secondaryText,
            ),
          ),
        ],
      ],
    );
  }
  // Find the food listing belonging to a reservation.
  FoodListing? _findListing(String listingId) {
    for (final listing in _filteredData.listings) {
      if (listing.listingId == listingId) {
        return listing;
      }
    }

    return null;
  }
  // Retrieve the logged-in merchant's store name.
  Future<String> _getStoreName() async {
    final supabase = Supabase.instance.client;
    final merchantId = supabase.auth.currentUser?.id;

    if (merchantId == null) {
      return 'Store name unavailable';
    }

    try {
      final result = await supabase
          .from('merchants')
          .select('business_name')
          .eq('user_id', merchantId)
          .maybeSingle();

      return result?['business_name']?.toString()
          ?? 'Store name unavailable';
    } catch (e) {
      return 'Store name unavailable';
    }
  }
  // Generate a recommendation based on expired food.
  String _buildReportRecommendation() {
    final categories = _categoryBreakdown
        .where((category) => category.expiredPortions > 0)
        .toList();

    if (_categoryBreakdown.isEmpty) {
      return 'No food performance records are available '
          'for the selected period.';
    }

    if (categories.isEmpty) {
      return 'No remaining expired portions were recorded '
          'for the selected period. Continue monitoring '
          'your food collection patterns.';
    }

    final highestExpired = categories
        .map((category) => category.expiredPortions)
        .reduce((a, b) => a > b ? a : b);

    final highestCategories = categories
        .where((category) =>
    category.expiredPortions == highestExpired)
        .map((category) => category.category)
        .toList();

    highestCategories.sort();

    final categoryNames = highestCategories.join(' and ');

    final expiryMessage = highestCategories.length == 1
        ? '$categoryNames recorded $highestExpired expired or unclaimed portions.'
        : '$categoryNames each recorded $highestExpired expired or unclaimed portions';

    return '$expiryMessage '
        'Consider increasing clearance discounts to 65-70% '
        'or switching final unsold units to RM0.00 Food Aid '
        '45 minutes before closing.';
  }
  Widget _reportMetricRow(
      String title,
      String value, {
        Color? valueColor,
        bool bold = false,
        double fontSize = 13,
      }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: fontSize,
                color: bold ? textColor : secondaryText,
                fontWeight: bold
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
            ),
          ),

          const SizedBox(width: 8),

          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: fontSize,
                color: valueColor ?? textColor,
                fontWeight: bold
                    ? FontWeight.bold
                    : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
  // Sales & Payments tab
  Widget _buildTransactionsTab() {

    final periodReservationIds = _filteredData.periodReservations
        .map((reservation) => reservation.reservationId)
        .toSet();

    final periodPaymentIds = _filteredData.periodPayments
        .map((payment) => payment.reservationId)
        .toSet();

    final reservations = _filteredData.reservations.where((reservation) {
      return periodReservationIds.contains(reservation.reservationId) ||
          periodPaymentIds.contains(reservation.reservationId);
    }).toList();

    final filteredReservations = reservations.where((reservation) {
      final payment = _filteredData.getPayment(
        reservation.reservationId,
      );

      final isFree = reservation.isFreeReservation;

      switch (_selectedPayment) {
        case 'Paid':
          return payment?.isPaid == true &&
              periodPaymentIds.contains(reservation.reservationId);

        case 'Free':
          return isFree &&
              periodReservationIds.contains(reservation.reservationId);

        case 'Refunded':
          return payment?.isRefunded == true &&
              periodPaymentIds.contains(reservation.reservationId);

        default:
          return true;
      }
    }).toList();

    filteredReservations.sort((a, b) {
      return _getTransactionDate(b, _filteredData)
          .compareTo(
        _getTransactionDate(a, _filteredData),
      );
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [

        // Payment Channel Summary
        _sectionTitle(
          'Payment Channel Summary',
          subtitle:
          'Payment methods based on the selected date and category.',
        ),

        const SizedBox(height: 12),

        _buildRealPaymentMethods(),

        const SizedBox(height: 22),

        // Transactions header
        _sectionTitle(
          'Transactions',
          subtitle:
          '${filteredReservations.length} reservation records found.',
        ),

        const SizedBox(height: 12),

        // Payment filters
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            'All',
            'Paid',
            'Free',
            'Refunded',
          ].map((filter) {
            final selected = _selectedPayment == filter;

            return ChoiceChip(
              label: Text(filter),
              selected: selected,
              onSelected: (_) {
                setState(() {
                  _selectedPayment = filter;
                });
              },
              selectedColor: lightGreen,
              labelStyle: TextStyle(
                fontSize: 11,
                color: selected
                    ? darkGreen
                    : secondaryText,
                fontWeight: selected
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
              side: BorderSide(
                color: selected
                    ? primaryGreen
                    : borderColor,
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 12),

        // Empty transaction message
        if (filteredReservations.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(25),
              child: Text(
                'No ${_selectedPayment == 'All'
                    ? ''
                    : '${_selectedPayment.toLowerCase()} '}'
                    'transactions found for the selected period.',
              ),
            ),
          ),

        // Individual transaction cards
        ...filteredReservations.map((reservation) {
          final listing = _findListing(reservation.listingId);

          return _buildRealTransactionCard(
            reservation: reservation,
            listing: listing,
          );
        }),
      ],
    );
  }

  DateTime _getTransactionDate(
      MerchantReservation reservation,
      MerchantAnalyticsData data,
      ) {
    final payment = data.getPayment(
      reservation.reservationId,
    );

    if (payment?.paidAt != null &&
        data.isWithinPeriod(payment!.paidAt)) {
      return payment.paidAt!;
    }

    return reservation.reservedAt ??
        DateTime.fromMillisecondsSinceEpoch(0);
  }

  // Listed & Expired tab
  Widget _buildInventoryTab() {
    final listings = _analyticsService.getInventoryListings(
      _filteredData,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'Food Listings',
          subtitle: '${listings.length} relevant food batches. '
              'Showing lifetime quantities.',
        ),

        const SizedBox(height: 12),

        if (listings.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(25),
              child: Text(
                'No food listings found for this filter.',
              ),
            ),
          ),

        ...listings.map((listing) {
          return _buildRealInventoryCard(
            listing: listing,
          );
        }),
      ],
    );
  }
  // Payment Channel Summary
  Widget _buildRealPaymentMethods() {
    final financial = _financialSummary;
    final channels = _paymentChannels;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Total Paid Transactions: ${financial.paidTransactions}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),

          const SizedBox(height: 12),

          ...channels.map((channel) {
            IconData icon;

            switch (channel.channel) {
              case 'FPX Online Banking':
                icon = Icons.account_balance_outlined;
                break;

              case 'Debit / Credit Card':
                icon = Icons.credit_card_outlined;
                break;

              case 'e-Wallet':
                icon = Icons.account_balance_wallet_outlined;
                break;

              default:
                icon = Icons.payments_outlined;
            }

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Icon(
                    icon,
                    color: primaryGreen,
                    size: 18,
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          channel.channel,
                          style: const TextStyle(fontSize: 12),
                        ),
                        Text(
                          '${channel.paidTransactions} paid'
                              ' · ${channel.refundedTransactions} refunded',
                          style: const TextStyle(
                            fontSize: 10,
                            color: secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Text(
                    'RM ${channel.netAmount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ],
              ),
            );
          }),

          const Divider(),

          Row(
            children: [
              const Icon(
                Icons.volunteer_activism_outlined,
                color: primaryGreen,
                size: 18,
              ),

              const SizedBox(width: 10),

              const Expanded(
                child: Text(
                  'Free Claims',
                  style: TextStyle(fontSize: 12),
                ),
              ),

              Text(
                '${financial.freeClaims} claims',
                style: const TextStyle(
                  fontSize: 11,
                  color: secondaryText,
                ),
              ),
            ],
          ),

          const Divider(),

          _reportMetricRow(
            'Gross Paid Sales',
            'RM ${financial.grossSales.toStringAsFixed(2)}',
          ),

          _reportMetricRow(
            'Refunds',
            'RM ${financial.refundedAmount.toStringAsFixed(2)}',
          ),

          _reportMetricRow(
            'Net Sales',
            'RM ${financial.netSales.toStringAsFixed(2)}',
            valueColor: primaryGreen,
            bold: true,
          ),
        ],
      ),
    );
  }
  // Individual transaction card
  Widget _buildRealTransactionCard({
    required MerchantReservation reservation,
    required FoodListing? listing,
  }) {
    final payment = _filteredData.getPayment(
      reservation.reservationId,
    );

    final verification = _filteredData.getVerification(
      reservation.reservationId,
    );

    final isFree = reservation.isFreeReservation;

    final reservationStatus =
    reservation.status.toLowerCase();

    String paymentStatus;

    if (payment?.isRefunded == true) {
      paymentStatus = 'Refunded';
    } else if (payment?.isPaid == true) {
      paymentStatus = 'Paid';
    } else if (payment?.isFailed == true) {
      paymentStatus = 'Failed';
    } else if (isFree) {
      paymentStatus = 'Free';
    } else if (payment?.isPending == true ||
        reservation.isPending) {
      paymentStatus = 'Pending';
    } else {
      paymentStatus = 'Not recorded';
    }

    final paymentMethod = payment?.paymentMethod ??
        (isFree ? 'Free Reservation' : 'Not recorded');

    // Display reservation status.
    String pickupStatus;

    if (reservationStatus == 'cancelled') {
      pickupStatus = 'Cancelled';
    } else if (reservation.isExpired) {
      pickupStatus = 'Expired';
    } else if (reservation.isMissed) {
      pickupStatus = 'Missed Pickup';
    } else if (verification?.isVerified == true &&
        reservation.isCompleted) {
      pickupStatus = 'Completed';
    } else if (reservation.isCompleted) {
      pickupStatus = 'Verification Missing';
    } else if (reservation.isConfirmed) {
      pickupStatus = listing != null &&
          _analyticsService.isOverdueReservation(
            reservation,
            listing,
          )
          ? 'Pickup Overdue'
          : 'Awaiting Pickup';
    } else if (reservation.isPending) {
      pickupStatus = 'Pending Payment';
    } else {
      pickupStatus = 'Unknown';
    }

    // Reservation amount, not confirmed payment.
    final amount = isFree
        ? 'FREE'
        : 'RM ${(payment?.amount ?? reservation.totalPrice)
        .toStringAsFixed(2)}';

    Color statusColor;

    switch (paymentStatus) {
      case 'Paid':
        statusColor = Colors.green;
        break;

      case 'Free':
        statusColor = Colors.blue;
        break;

      case 'Refunded':
        statusColor = Colors.red;
        break;

      case 'Failed':
        statusColor = Colors.red;
        break;

      case 'Pending':
        statusColor = Colors.orange;
        break;

      default:
        statusColor = Colors.grey;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // Reservation ID and payment status
          Row(
            children: [
              Expanded(
                child: Text(
                  'ORD-${reservation.reservationId.split('-').first.toUpperCase()}',
                  style: const TextStyle(
                    fontSize: 9,
                    fontFamily: 'monospace',
                    color: Color(0xFF475569),
                    // fontWeight: FontWeight.w600,
                  ),
                ),
              ),

              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  paymentStatus,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 9),

          // Food name
          Text(
            listing?.foodName ??
                'Food listing unavailable',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),

          const SizedBox(height: 5),

          // Reserved quantity
          Text(
            'Quantity: ${reservation.quantity} portions',
            style: const TextStyle(
              fontSize: 11,
              color: secondaryText,
            ),
          ),

          const Divider(height: 20),

          // Payment method and pickup status
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Payment Method',
                      style: TextStyle(
                        fontSize: 10,
                        color: secondaryText,
                      ),
                    ),

                    const SizedBox(height: 3),

                    Text(
                      paymentMethod,
                      style: const TextStyle(
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'Reservation Status',
                      style: TextStyle(
                        fontSize: 10,
                        color: secondaryText,
                      ),
                    ),

                    const SizedBox(height: 3),

                    Text(
                      pickupStatus,
                      style: const TextStyle(
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Reservation amount
          Align(
            alignment: Alignment.centerRight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Text(
                  'Reservation Amount',
                  style: TextStyle(
                    fontSize: 10,
                    color: secondaryText,
                  ),
                ),

                Text(
                  amount,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: primaryGreen,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  // Individual food listing card
  Widget _buildRealInventoryCard({
    required FoodListing listing,
  }) {
    final available =
    _analyticsService.isListingAvailable(listing)
        ? listing.quantityAvailable
        : 0;

    final isExpired =
    _analyticsService.isListingExpired(listing);

    // Get reservations belonging to this listing.
    final reservations = _filteredData.reservations
        .where(
          (reservation) =>
      reservation.listingId == listing.listingId,
    )
        .toList();

    // Count completed reservations.
    final collected = reservations
        .where(
          (reservation) =>
      reservation.status.toLowerCase() == 'completed',
    )
        .fold<int>(
      0,
          (total, reservation) =>
      total + reservation.quantity,
    );

    // Count reservations still within the pickup period.
    final openReservationPortions = reservations
        .where((reservation) {
      return _analyticsService.isOpenReservation(
        reservation,
        listing,
      );
    })
        .fold<int>(
      0,
          (total, reservation) =>
      total + reservation.quantity,
    );

    // Calculate the portion ledger.
    final expired = _analyticsService.calculateUnclaimedPortions(
      listing,
      _filteredData,
    );

    final openRes =
        (isExpired ? 0 : available) +
            openReservationPortions;

    final listed = collected + openRes + expired;

    // Determine listing status.
    String displayStatus;
    Color statusColor;

    switch (listing.displayStatus) {
      case ListingStatus.expired:
        displayStatus = 'Expired';
        statusColor = Colors.red;
        break;

      case ListingStatus.soldOut:
        displayStatus = 'Sold Out';
        statusColor = Colors.blue;
        break;

      case ListingStatus.lowStock:
        displayStatus = 'Low Stock';
        statusColor = Colors.orange;
        break;

      case ListingStatus.pending:
        displayStatus = 'Pending';
        statusColor = Colors.orange;
        break;

      case ListingStatus.rejected:
        displayStatus = 'Rejected';
        statusColor = Colors.red;
        break;

      case ListingStatus.deleted:
        displayStatus = 'Deleted';
        statusColor = Colors.grey;
        break;

      case ListingStatus.active:
        displayStatus = 'Available';
        statusColor = primaryGreen;
        break;
    }

    // Determine the food price.
    final isFree = listing.donation || listing.price <= 0;

    final priceLabel = isFree
        ? 'FREE AID'
        : 'RM ${listing.price.toStringAsFixed(2)}';

    // Format pickup date.
    final date = listing.pickupStart.toLocal();

    final formattedDate =
        '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // Date, category and listing status.
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              Text(
                formattedDate,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade600,
                ),
              ),

              Text(
                '·',
                style: TextStyle(
                  color: Colors.grey.shade400,
                ),
              ),

              Text(
                listing.category,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade600,
                ),
              ),

              Text(
                '·',
                style: TextStyle(
                  color: Colors.grey.shade400,
                ),
              ),

              Text(
                displayStatus.toUpperCase(),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: statusColor,
                ),
              ),
            ],
          ),

          const SizedBox(height: 5),

          // Food name and price.
          Row(
            children: [
              Expanded(
                child: Text(
                  listing.foodName,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
              ),

              const SizedBox(width: 8),

              Text(
                priceLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: isFree
                      ? Colors.orange.shade800
                      : textColor,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Four-part portion ledger.
          Row(
            children: [
              _ledgerValue(
                'Listed',
                '$listed',
                Colors.blue,
              ),

              _ledgerValue(
                'Collected',
                '$collected',
                Colors.green,
              ),

              _ledgerValue(
                'Open/Res',
                '$openRes',
                Colors.orange,
              ),

              _ledgerValue(
                'Expired',
                '$expired',
                Colors.red,
              ),
            ],
          ),
        ],
      ),
    );
  }
  // Individual portion ledger value
  Widget _ledgerValue(
      String title,
      String value,
      Color color,
      ) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            title,
            style: const TextStyle(
              fontSize: 10,
              color: secondaryText,
            ),
          ),
        ],
      ),
    );
  }

  // Reporting & Analytics page header.
  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Reporting & Analytics',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Track food listed, collected, expired, '
                    'sales & payment transactions.',
                style: TextStyle(
                  fontSize: 13,
                  color: secondaryText,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 10),

        ElevatedButton.icon(
          onPressed: _showReportDialog,
          icon: const Icon(
            Icons.description_outlined,
            size: 17,
          ),
          label: const Text('Generate Report'),
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryGreen,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 12,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    );
  }

  // Filter Analysis (Date Range & Food Category).
  Widget _buildFilters() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),

          // Date range filters.
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: _dateOptions.map((date) {
              final selected = _selectedDate == date;

              return ChoiceChip(
                label: Text(date),
                selected: selected,
                onSelected: (_) {
                  setState(() {
                    _selectedDate = date;
                  });
                },
                selectedColor: lightGreen,
                backgroundColor: Colors.white,
                labelStyle: TextStyle(
                  fontSize: 12,
                  color: selected
                      ? darkGreen
                      : secondaryText,
                  fontWeight: selected
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
                side: BorderSide(
                  color: selected
                      ? primaryGreen
                      : borderColor,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 8),

          // Food category filter.
          DropdownButtonFormField<String>(
            initialValue: _selectedCategory,
            isExpanded: true,
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                  color: borderColor,
                ),
              ),
            ),
            items: _categories.map((category) {
              return DropdownMenuItem(
                value: category,
                child: Text(
                  category,
                  style: const TextStyle(fontSize: 13),
                ),
              );
            }).toList(),
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _selectedCategory = value;
                });
              }
            },
          ),
        ],
      ),
    );
  }

  // Individual KPI card design.
  Widget _buildStyledKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Colors.grey.shade200,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  color: iconColor,
                  size: 20,
                ),
              ),

              const SizedBox(width: 8),

              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  // Performance Overview (Four KPI Cards).
  Widget _buildKpiCards() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'Performance Overview',
          subtitle:
          'A quick summary of SecondPlate food '
              'redistribution activity.',
        ),

        const SizedBox(height: 12),

        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          mainAxisExtent: 165,
          children: [
            _buildStyledKpiCard(
              title: 'Food Listed',
              value: '${_summary.listingCount}',
              subtitle: 'Total listings in selected period',
              icon: Icons.restaurant_menu,
              iconColor: Colors.green,
            ),

            _buildStyledKpiCard(
              title: 'Collected',
              value: '${_summary.collectedPortions}',
              subtitle: 'Completed reservation portions',
              icon: Icons.check_circle_outline,
              iconColor: Colors.teal,
            ),

            _buildStyledKpiCard(
              title: 'Expired / Unclaimed',
              value: '${_summary.expiredAvailablePortions}',
              subtitle: 'Expired stock & overdue pickups',
              icon: Icons.warning_amber_outlined,
              iconColor: Colors.red,
            ),

            _buildStyledKpiCard(
              title: 'Net Sales',
              value: 'RM ${_financialSummary.netSales.toStringAsFixed(2)}',
              subtitle: '${_financialSummary.paidTransactions} paid transactions',
              icon: Icons.payments_outlined,
              iconColor: Colors.blue,
            ),
          ],
        ),
      ],
    );
  }

  // Patterns / Listed & Expired / Sales & Payments.
  Widget _buildTabs() {
    return Container(
      decoration: _cardDecoration(),
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        labelColor: primaryGreen,
        unselectedLabelColor: secondaryText,
        indicatorColor: primaryGreen,
        indicatorWeight: 3,
        labelStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
        tabs: const [
          Tab(
            icon: Icon(
              Icons.insights_outlined,
              size: 17,
            ),
            text: 'Patterns',
          ),

          Tab(
            icon: Icon(
              Icons.inventory_outlined,
              size: 17,
            ),
            text: 'Listed & Expired',
          ),

          Tab(
            icon: Icon(
              Icons.receipt_long_outlined,
              size: 17,
            ),
            text: 'Sales & Payments',
          ),
        ],
      ),
    );
  }
  // Patterns tab design.
  Widget _buildPatternsTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDynamicCategoryBreakdown(),

        const SizedBox(height: 20),

        _sectionTitle(
          'User Demand Pattern',
          subtitle:
          'Pending, confirmed and completed reservation portions '
              'grouped by current scheduled pickup time. ',
        ),

        const SizedBox(height: 12),

        _buildDynamicDemandPattern(),

        const SizedBox(height: 20),

        _sectionTitle(
          'SecondPlate Food Planning Insight',
        ),

        const SizedBox(height: 20),

        _buildDynamicPlanningInsights(),
      ],
    );
  }

// Food Performance by Category.
  Widget _buildDynamicCategoryBreakdown() {
    final data = _analyticsService.calculateCategoryInventory(
      _filteredData,
    );

    const collectedColor = Color(0xFF059669);
    const expiredColor = Color(0xFFFF174D);
    const pendingColor = Color(0xFFE5E7EB);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Chart title and selected date filter.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Text(
                  'Food Performance by Category',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
              ),

              const SizedBox(width: 12),

              Text(
                _selectedDate,
                style: const TextStyle(
                  fontSize: 12,
                  color: secondaryText,
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          const Text(
            'Lifetime inventory of listings relevant '
                'to the selected period.',
            style: TextStyle(
              fontSize: 11,
              color: secondaryText,
            ),
          ),

          const SizedBox(height: 18),

          if (data.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'No category data available.',
                ),
              ),
            ),

          ...data.map((item) {
            final total = item.totalListedPortions;

            return Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Category name and quantities.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          item.category,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: textColor,
                          ),
                        ),
                      ),

                      const SizedBox(width: 8),

                      Text(
                        '${item.collectedPortions} col · '
                            '${item.expiredPortions} exp · '
                            '${item.activePendingPortions} open / '
                            '$total '
                            '(${item.collectionRate.toStringAsFixed(1)}%)',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 11,
                          color: secondaryText,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Stacked progress bar.
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      height: 10,
                      child: total == 0
                          ? const ColoredBox(
                        color: pendingColor,
                        child: SizedBox.expand(),
                      )
                          : Row(
                        children: [
                          if (item.collectedPortions > 0)
                            Expanded(
                              flex: item.collectedPortions,
                              child: const ColoredBox(
                                color: collectedColor,
                                child: SizedBox.expand(),
                              ),
                            ),

                          if (item.expiredPortions > 0)
                            Expanded(
                              flex: item.expiredPortions,
                              child: const ColoredBox(
                                color: expiredColor,
                                child: SizedBox.expand(),
                              ),
                            ),

                          if (item.activePendingPortions > 0)
                            Expanded(
                              flex: item.activePendingPortions,
                              child: const ColoredBox(
                                color: pendingColor,
                                child: SizedBox.expand(),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),

          // Chart legend.
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _buildCategoryLegend(
                'Collected',
                collectedColor,
              ),
              _buildCategoryLegend(
                'Expired',
                expiredColor,
              ),
              _buildCategoryLegend(
                'Active / Pending',
                pendingColor,
              ),
            ],
          ),
        ],
      ),
    );
  }
  Widget _buildCategoryLegend(
      String label,
      Color color,
      ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),

        const SizedBox(width: 5),

        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: secondaryText,
          ),
        ),
      ],
    );
  }

// User Demand Pattern.
  Widget _buildDynamicDemandPattern() {
    final data = _demandByTimeWindow;

    final maxDemand = data
        .map((item) => item.reservedPortions)
        .fold<int>(0, (a, b) => a > b ? a : b);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: data.map((item) {
          final progress = maxDemand == 0
              ? 0.0
              : item.reservedPortions / maxDemand;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment:
                  MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        item.timeWindow,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    Text(
                      '${item.reservedPortions} portions reserved',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // Orange demand progress bar.
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: Colors.grey.shade200,
                    valueColor:
                    const AlwaysStoppedAnimation<Color>(
                      Colors.orange,
                    ),
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  '${item.collectedPortions} portions collected',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

// SecondPlate Food Planning Insights.
  Widget _buildDynamicPlanningInsights() {
    final demandInsights = <String>[];
    final wasteInsights = <String>[];

    // DEMAND PATTERN INSIGHTS
    final demand = _demandByTimeWindow;

    if (demand.isNotEmpty) {
      final highestDemand = demand.reduce(
            (a, b) =>
        a.reservedPortions >= b.reservedPortions
            ? a
            : b,
      );

      if (highestDemand.reservedPortions > 0) {
        demandInsights.add(
          'Your highest reservation demand is during '
              '${highestDemand.timeWindow}, with '
              '${highestDemand.reservedPortions} portions reserved. '
              'Consider scheduling available surplus food during this pickup period.',
        );
      }
    }

    if (_summary.collectedPortions > 0) {
      demandInsights.add(
        '${_summary.collectedPortions} portions have been '
            'successfully collected. Keep monitoring collection '
            'patterns to improve your surplus planning.',
      );
    }

    if (demandInsights.isEmpty) {
      demandInsights.add(
        'No reservation demand data is available for the '
            'selected filters. Continue monitoring your '
            'reservation patterns.',
      );
    }

    // WASTE REDUCTION INSIGHTS
    // Calculate current available portions.
    final currentAvailable =
        _summary.currentAvailablePortions;

// Recommendation for available food.
    if (currentAvailable > 0) {
      wasteInsights.add(
        'You currently have $currentAvailable available portions. '
            'Consider promoting these portions before the pickup deadline.',
      );
    }

// Recommendation for expired food.
    if (_summary.expiredAvailablePortions > 0) {
      wasteInsights.add(
        _buildReportRecommendation(),
      );
    }

    // Count pending and confirmed reservation portions.
    final pendingPickup =
        _summary.pendingPickupPortions;

    if (pendingPickup > 0) {
      wasteInsights.add(
        '$pendingPickup portions are awaiting pickup. '
            'Monitor these reservations and remind customers '
            'about their collection time.',
      );
    }

    if (wasteInsights.isEmpty) {
      wasteInsights.add(
        'No major surplus planning issues were detected '
            'for the selected filters. Continue monitoring '
            'your listings and reservations.',
      );
    }

    // -------------------------
    // INSIGHT SECTION UI
    // -------------------------

    Widget buildInsightSection({
      required String title,
      required IconData icon,
      required List<String> insights,
    }) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFF334155),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  color: primaryGreen,
                  size: 18,
                ),

                const SizedBox(width: 8),

                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Insight messages.
            ...insights.map(
                  (insight) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.lightbulb_outline,
                      color: Color(0xFF34D399),
                      size: 17,
                    ),

                    const SizedBox(width: 8),

                    Expanded(
                      child: Text(
                        insight,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFE2E8F0),
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    // -------------------------
    // MAIN PLANNING INSIGHTS CARD
    // -------------------------

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF1E293B),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Main heading.
          Row(
            children: [
              const Icon(
                Icons.auto_awesome,
                color: Color(0xFF34D399),
                size: 20,
              ),

              const SizedBox(width: 9),

              const Expanded(
                child: Text(
                  'Food Planning Insights',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF34D399),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Demand Pattern section.
          buildInsightSection(
            title: 'Demand Pattern:',
            icon: Icons.trending_up,
            insights: demandInsights,
          ),

          const SizedBox(height: 12),

          // Waste Reduction Plan section.
          buildInsightSection(
            title: 'Waste Reduction Plan:',
            icon: Icons.eco_outlined,
            insights: wasteInsights,
          ),
        ],
      ),
    );
  }

  // Display the currently selected tab.
  Widget _buildSelectedTab() {
    switch (_tabController.index) {
      case 0:
        return _buildPatternsTab();

      case 1:
        return _buildInventoryTab();

      case 2:
        return _buildTransactionsTab();

      default:
        return const SizedBox.shrink();
    }
  }

  // Generate and download Merchant Report as PDF.
  Future<void> _exportMerchantReportPdf() async {
    final data = _filteredData;
    final summary = _summary;
    final financial = _financialSummary;
    final channels = _paymentChannels;

    // Get relevant inventory listings.
    final inventoryListings =
    _analyticsService.getInventoryListings(data);

    // Calculate lifetime Open/Res portions.
    final inventoryOpenRes =
        summary.totalListedPortions -
            summary.lifetimeCollectedPortions -
            summary.lifetimeExpiredPortions;

    // Get reservations within the selected period.
    final periodReservationIds = data.periodReservations
        .map((reservation) => reservation.reservationId)
        .toSet();

    // Get payments within the selected period.
    final periodPaymentIds = data.periodPayments
        .map((payment) => payment.reservationId)
        .toSet();

    // Get relevant transaction records.
    final reportReservations = data.reservations.where((reservation) {
      return periodReservationIds.contains(
        reservation.reservationId,
      ) || periodPaymentIds.contains(
        reservation.reservationId,
      );
    }).toList();

    reportReservations.sort((a, b) {
      return _getTransactionDate(b, data)
          .compareTo(
        _getTransactionDate(a, data),
      );
    });

    final selectedDate = _selectedDate;
    final selectedCategory = _selectedCategory;
    final recommendation = _buildReportRecommendation();
    final generatedAt = DateTime.now();

    try {
      final storeName = await _getStoreName();

      if (!mounted) return;

      final pdf = pw.Document();

      // Load SecondPlate logo from project assets.
      final logoData = await rootBundle.load(
        'assets/logo.png',
      );

      final logoImage = pw.MemoryImage(
        logoData.buffer.asUint8List(
          logoData.offsetInBytes,
          logoData.lengthInBytes,
        ),
      );

      // Format currency.
      String money(double amount) {
        return 'RM ${amount.toStringAsFixed(2)}';
      }

      // Format date and time.
      String formatDate(DateTime? date) {
        if (date == null) return '-';

        final local = date.toLocal();

        return local.toString().substring(0, 16);
      }

      // PDF section title.
      pw.Widget sectionTitle(String title) {
        return pw.Padding(
          padding: const pw.EdgeInsets.only(
            top: 18,
            bottom: 10,
          ),
          child: pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 15,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.green800,
            ),
          ),
        );
      }

      // PDF summary row.
      pw.Widget metricRow(String label, String value) {
        return pw.Padding(
          padding: const pw.EdgeInsets.symmetric(
            vertical: 5,
          ),
          child: pw.Row(
            mainAxisAlignment:
            pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Text(label),
              ),
              pw.Text(
                value,
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        );
      }

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),

          // Footer on every page.
          footer: (context) {
            return pw.Container(
              alignment: pw.Alignment.centerRight,
              margin: const pw.EdgeInsets.only(top: 15),
              child: pw.Text(
                'SecondPlate | Page '
                    '${context.pageNumber} of '
                    '${context.pagesCount}',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey600,
                ),
              ),
            );
          },

          build: (context) => [
            // Report header
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(18),
              decoration: pw.BoxDecoration(
                color: PdfColors.green800,
                borderRadius: pw.BorderRadius.circular(8),
              ),

              child: pw.Row(
                mainAxisAlignment:
                pw.MainAxisAlignment.spaceBetween,

                crossAxisAlignment:
                pw.CrossAxisAlignment.center,

                children: [
                  // Left side: Report title.
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment:
                      pw.CrossAxisAlignment.start,

                      children: [
                        pw.Text(
                          'SecondPlate',
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 24,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),

                        pw.SizedBox(height: 5),

                        pw.Text(
                          'Merchant Reporting & Analytics',
                          style: const pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),

                  pw.SizedBox(width: 15),

                  // Right side: Circular SecondPlate logo.
                  pw.ClipOval(
                    child: pw.Image(
                      logoImage,
                      width: 65,
                      height: 65,
                      fit: pw.BoxFit.cover,
                    ),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 15),

            // Report information.
            pw.Text('Store: $storeName'),
            pw.Text('Period: $selectedDate'),
            pw.Text('Category: $selectedCategory'),
            pw.Text(
              'Generated: ${formatDate(generatedAt)}',
            ),

            // Food performance summary.
            sectionTitle('1. Food Performance Summary'),

            metricRow(
              'New Food Listings',
              '${summary.foodListed} batches',
            ),

            metricRow(
              'Collected in Period',
              '${summary.collectedPortions}',
            ),

            metricRow(
              'Expired / Unclaimed in Period',
              '${summary.expiredAvailablePortions}',
            ),

            metricRow(
              'Free Donation Portions Collected',
              '${summary.freeDonatedPortions}',
            ),

            pw.Divider(),

            pw.Text(
              'Lifetime Inventory of Relevant Listings',
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.green800,
              ),
            ),

            metricRow(
              'Relevant Food Batches',
              '${inventoryListings.length}',
            ),

            metricRow(
              'Estimated Listed Portions',
              '${summary.totalListedPortions}',
            ),

            metricRow(
              'Lifetime Collected Portions',
              '${summary.lifetimeCollectedPortions}',
            ),

            metricRow(
              'Lifetime Expired Portions',
              '${summary.lifetimeExpiredPortions}',
            ),

            metricRow(
              'Open/Res',
              '$inventoryOpenRes',
            ),

            metricRow(
              'Lifetime Collection Rate',
              '${summary.collectionRate.toStringAsFixed(1)}%',
            ),

            metricRow(
              'Lifetime Expiry Rate',
              '${summary.expiryRate.toStringAsFixed(1)}%',
            ),

            // Financial summary.
            sectionTitle('2. Financial Summary'),

            metricRow(
              'Gross Paid Sales',
              money(financial.grossSales),
            ),

            metricRow(
              'Refunds',
              money(financial.refundedAmount),
            ),

            pw.Divider(),

            metricRow(
              'Net Sales',
              money(financial.netSales),
            ),

            metricRow(
              'Paid Transactions',
              '${financial.paidTransactions}',
            ),

            metricRow(
              'Refunded Transactions',
              '${financial.refundedTransactions}',
            ),

            metricRow(
              'Free Claims',
              '${financial.freeClaims}',
            ),

            // Payment channels.
            sectionTitle('3. Payment Channel Summary'),

            pw.TableHelper.fromTextArray(
              headers: [
                'Channel',
                'Paid',
                'Refunded',
                'Gross Sales',
                'Refunds',
                'Net Sales',
              ],
              data: channels.map((channel) {
                return [
                  channel.channel,
                  '${channel.paidTransactions}',
                  '${channel.refundedTransactions}',
                  money(channel.grossAmount),
                  money(channel.refundedAmount),
                  money(channel.netAmount),
                ];
              }).toList(),

              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.green800,
              ),

              headerStyle: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
              ),

              cellStyle: const pw.TextStyle(
                fontSize: 10,
              ),

              cellPadding: const pw.EdgeInsets.all(7),
            ),

            // Food listings breakdown.
            sectionTitle('4. Food Listings Breakdown'),

            pw.Text(
              'Lifetime inventory quantities of relevant food listings.',
              style: const pw.TextStyle(
                fontSize: 10,
                color: PdfColors.grey700,
              ),
            ),

            pw.SizedBox(height: 8),

            if (inventoryListings.isEmpty)
              pw.Text('No food listings found.'),

            if (inventoryListings.isNotEmpty)
              pw.TableHelper.fromTextArray(
                headers: [
                  'Food Name',
                  'Est. Listed',
                  'Collected',
                  'Open/Res',
                  'Expired',
                ],

                data: inventoryListings.map((listing) {
                  final reservations =
                  data.reservations.where(
                        (reservation) =>
                    reservation.listingId ==
                        listing.listingId,
                  );

                  int collected = 0;
                  int reserved = 0;

                  for (final reservation in reservations) {
                    if (reservation.isCompleted) {
                      collected += reservation.quantity;
                    } else if (_analyticsService.isOpenReservation(
                      reservation,
                      listing,
                    )) {
                      reserved += reservation.quantity;
                    }
                  }

                  final expired =
                  _analyticsService.calculateUnclaimedPortions(
                    listing,
                    data,
                  );

                  final available =
                  _analyticsService.isListingAvailable(
                    listing,
                  )
                      ? listing.quantityAvailable
                      : 0;

                  final openRes = available + reserved;

                  final estimatedListed =
                      collected + openRes + expired;

                  return [
                    listing.foodName,
                    '$estimatedListed',
                    '$collected',
                    '$openRes',
                    '$expired',
                  ];
                }).toList(),

                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.green800,
                ),

                headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 9,
                ),

                cellStyle: const pw.TextStyle(
                  fontSize: 9,
                ),

                cellPadding: const pw.EdgeInsets.all(6),
              ),

            // Transaction details.
            sectionTitle('5. Transaction Details'),

            if (reportReservations.isEmpty)
              pw.Text('No transaction records found.'),

            if (reportReservations.isNotEmpty)
              pw.TableHelper.fromTextArray(
                headers: [
                  'Food',
                  'Qty',
                  'Transaction Amount',
                  'Method',
                  'Payment',
                  'Pickup',
                  'Date',
                ],

                data: reportReservations.map((reservation) {
                  final payment = data.getPayment(
                    reservation.reservationId,
                  );
                  final verification = data.getVerification(
                    reservation.reservationId,
                  );

                  String foodName = 'Unknown Food';

                  for (final listing in data.listings) {
                    if (listing.listingId ==
                        reservation.listingId) {
                      foodName = listing.foodName;
                      break;
                    }
                  }

                  final isFree = reservation.isFreeReservation;

                  String paymentStatus;

                  if (payment?.isRefunded == true) {
                    paymentStatus = 'Refunded';
                  } else if (payment?.isPaid == true) {
                    paymentStatus = 'Paid';
                  } else if (payment?.isFailed == true) {
                    paymentStatus = 'Failed';
                  } else if (isFree) {
                    paymentStatus = 'Free';
                  } else if (payment?.isPending == true ||
                      reservation.isPending) {
                    paymentStatus = 'Pending';
                  } else {
                    paymentStatus = 'Not recorded';
                  }
                  final paymentMethod = payment?.paymentChannel ??
                      (isFree ? 'Free Reservation' : '-');

                  String pickupStatus;

                  if (reservation.isCancelled) {
                    pickupStatus = 'Cancelled';
                  } else if (reservation.isExpired) {
                    pickupStatus = 'Expired';
                  } else if (reservation.isMissed) {
                    pickupStatus = 'Missed Pickup';
                  } else if (reservation.isCompleted &&
                      verification?.isVerified == true) {
                    pickupStatus = 'Completed';
                  } else if (reservation.isCompleted) {
                    pickupStatus = 'Verification Missing';
                  } else if (reservation.isConfirmed) {
                    final matchingListings = data.listings.where(
                          (item) => item.listingId == reservation.listingId,
                    );

                    final listing = matchingListings.isNotEmpty
                        ? matchingListings.first
                        : null;

                    pickupStatus = listing != null &&
                        _analyticsService.isOverdueReservation(
                          reservation,
                          listing,
                        )
                        ? 'Pickup Overdue'
                        : 'Awaiting Pickup';
                  } else if (reservation.isPending) {
                    pickupStatus = 'Pending Payment';
                  } else {
                    pickupStatus = reservation.status;
                  }

                  final transactionDate =
                  _getTransactionDate(reservation, data);

                  return [
                    foodName,
                    '${reservation.quantity}',
                    money(
                      payment?.amount ??
                          reservation.totalPrice,
                    ),
                    paymentMethod,
                    paymentStatus,
                    pickupStatus,
                    formatDate(transactionDate),
                  ];
                }).toList(),

                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.green800,
                ),

                headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 9,
                ),

                cellStyle: const pw.TextStyle(
                  fontSize: 9,
                ),

                cellPadding: const pw.EdgeInsets.all(6),
              ),

            // Recommendation.
            sectionTitle('6. SecondPlate Planning Insight'),

            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(12),
              color: PdfColors.green50,
              child: pw.Text(
                recommendation,
                style: const pw.TextStyle(
                  fontSize: 11,
                ),
              ),
            ),

            // Important report notes.
            sectionTitle('7. Report Notes'),

            pw.Text(
              '1. New food listings are based on creation dates.\n\n'
                  '2. Period collections are based on successful '
                  'pickup verification dates.\n\n'
                  '3. Expired/unclaimed portions include remaining '
                  'expired stock and confirmed reservations that '
                  'have passed their pickup deadlines.\n\n'
                  '4. Financial information is based on recorded '
                  'simulated payment transactions.\n\n'
                  '5. Net sales exclude fully refunded payments. '
                  'Refunds are grouped by the original payment date.\n\n'
                  '6. Free claims count confirmed and completed free, '
                  'reservations, not individual food portions or'
                  'successful food collections.\n\n'
                  '7. Listed portions are estimated using current '
                  'stock and reservation records. Permanently missed '
                  'reservations are excluded from current inventory '
                  'because their final stock outcome is not recorded.\n\n'
                  '8. Inventory quantities and inventory rates represent '
                  'the lifetime performance of relevant food listings, '
                  'not historical stock snapshots.\n\n'
                  '9. Transaction details include reservations or '
                  'payments recorded within the selected period.\n\n'
                  '10. Transaction amounts represent the recorded '
                  'payment amount or expected reservation price. '
                  'Only successful, non-refunded payments contribute '
                  'to net sales.',
              style: const pw.TextStyle(
                fontSize: 10,
                color: PdfColors.grey700,
              ),
            ),
          ],
        ),
      );

      // Convert PDF document into file bytes.
      final pdfBytes = await pdf.save();

      final fileName =
          'SecondPlate_Merchant_Report_'
          '${generatedAt.millisecondsSinceEpoch}';

      // Open Save As dialog.
      final savedPath = await FileSaver.instance.saveAs(
        name: fileName,
        bytes: pdfBytes,
        fileExtension: 'pdf',
        mimeType: MimeType.custom,
        customMimeType: 'application/pdf',
      );

      if (!mounted) return;

      if (savedPath == null || savedPath.isEmpty) {
        _showCopyMessage('PDF download cancelled.');
        return;
      }

      _showCopyMessage(
        'Merchant report PDF downloaded successfully!',
      );
    } catch (e) {
      if (!mounted) return;

      _showCopyMessage(
        'PDF export failed: $e',
      );
    }
  }

  // Display a notification message.
  void _showCopyMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }
  // Generate Merchant Report.
  Future<void> _showReportDialog() async {
    final storeName = await _getStoreName();

    if (!mounted) return;

    final listings = _analyticsService.getInventoryListings(
      _filteredData,
    );

    final financial = _financialSummary;
    final newListings = _summary.foodListed;

    // Use the same calculations as the dashboard.
    final totalCollected = _summary.collectedPortions;

    final totalPending = _summary.pendingPickupPortions;

    final totalExpired = _summary.expiredAvailablePortions;

    final totalListed = _summary.totalListedPortions;

    final collectionRate = _summary.collectionRate;

    final expiryRate = _summary.expiryRate;

    final categoryName = _selectedCategory == 'All Food Categories'
        ? 'All'
        : _selectedCategory;

    final recommendation = _buildReportRecommendation();

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 20,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 560,
            ),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [

                    // Report header and close button.
                    Row(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding:
                              const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: lightGreen,
                                borderRadius:
                                BorderRadius.circular(5),
                              ),
                              child: const Text(
                                'GENERATED MERCHANT REPORT',
                                style: TextStyle(
                                  color: darkGreen,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                          ),
                        ),

                        InkWell(
                          onTap: () =>
                              Navigator.pop(dialogContext),
                          borderRadius:
                          BorderRadius.circular(30),
                          child: Container(
                            padding:
                            const EdgeInsets.all(8),
                            decoration: const BoxDecoration(
                              color: Color(0xFFF1F5F9),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Color(0xFF94A3B8),
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    // Actual merchant store name.
                    Text(
                      storeName,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      'Date Scope: $_selectedDate'
                          ' · Category: $categoryName',
                      style: const TextStyle(
                        fontSize: 13,
                        color: secondaryText,
                      ),
                    ),

                    const SizedBox(height: 22),

                    // Performance and financial summary.
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: backgroundColor,
                        borderRadius:
                        BorderRadius.circular(20),
                        border: Border.all(
                          color: borderColor,
                        ),
                      ),
                      child: Column(
                        children: [
                          _reportMetricRow(
                            'New Food Listings:',
                            '$newListings batches',
                          ),

                          _reportMetricRow(
                            'Collected in Period:',
                            '$totalCollected portions',
                            valueColor: primaryGreen,
                          ),

                          _reportMetricRow(
                            'Expired in Period:',
                            '$totalExpired portions',
                            valueColor: Colors.red,
                          ),

                          const Divider(height: 20),

                          _reportMetricRow(
                            'Estimated Listed (Lifetime):',
                            '$totalListed portions '
                                '(${listings.length} batches)',
                          ),

                          _reportMetricRow(
                            'Lifetime Collection Rate:',
                            '${collectionRate.toStringAsFixed(1)}%',
                            valueColor: primaryGreen,
                          ),

                          _reportMetricRow(
                            'Lifetime Expiry Rate:',
                            '${expiryRate.toStringAsFixed(1)}%',
                            valueColor: Colors.red,
                          ),

                          const Divider(height: 20),

                          _reportMetricRow(
                            'Gross Paid Sales:',
                            'RM ${_financialSummary.grossSales.toStringAsFixed(2)}',
                          ),

                          _reportMetricRow(
                            'Refunds:',
                            'RM ${_financialSummary.refundedAmount.toStringAsFixed(2)}',
                          ),

                          const Divider(height: 20),

                          _reportMetricRow(
                            'Net Sales Revenue:',
                            'RM ${_financialSummary.netSales.toStringAsFixed(2)}',
                            bold: true,
                            valueColor: primaryGreen,
                            fontSize: 16,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Planning insight box.
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: lightGreen,
                        borderRadius:
                        BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFF86EFAC),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'SecondPlate Planning Insight',
                            style: TextStyle(
                              color: darkGreen,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 7),

                          Text(
                            recommendation,
                            style: const TextStyle(
                              color: darkGreen,
                              fontSize: 12,
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Download and copy buttons.
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _exportMerchantReportPdf,
                            icon: const Icon(
                              Icons.picture_as_pdf_outlined,
                              size: 19,
                            ),
                            label: const Text('Download PDF'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryGreen,
                              foregroundColor: Colors.white,
                              padding:
                              const EdgeInsets.symmetric(
                                vertical: 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius.circular(10),
                              ),
                              textStyle: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(width: 10),

                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              final report = '''
SECONDPLATE MERCHANT REPORT

Store: $storeName
Period: $_selectedDate
Category: $categoryName

----------------------------------------
PERIOD PERFORMANCE
----------------------------------------
New Food Listings: $newListings batches
Collected: $totalCollected portions
Expired / Unclaimed: $totalExpired portions
Free Donation Portions Collected: ${_summary.freeDonatedPortions}

----------------------------------------
LIFETIME INVENTORY OF RELEVANT LISTINGS
----------------------------------------
Relevant Food Batches: ${listings.length}
Estimated Listed: $totalListed portions
Lifetime Collected: ${_summary.lifetimeCollectedPortions} portions
Lifetime Expired: ${_summary.lifetimeExpiredPortions} portions
Collection Rate: ${collectionRate.toStringAsFixed(1)}%
Expiry Rate: ${expiryRate.toStringAsFixed(1)}%

----------------------------------------
CURRENT STOCK
----------------------------------------
Available Portions: ${_summary.currentAvailablePortions}
Pending Pickup: $totalPending portions

----------------------------------------
FINANCIAL SUMMARY
----------------------------------------
Gross Paid Sales: RM ${financial.grossSales.toStringAsFixed(2)}
Refunds: RM ${financial.refundedAmount.toStringAsFixed(2)}
Net Sales: RM ${financial.netSales.toStringAsFixed(2)}

Paid Transactions: ${financial.paidTransactions}
Refunded Transactions: ${financial.refundedTransactions}
Free Claims: ${financial.freeClaims}

----------------------------------------
PLANNING RECOMMENDATION
----------------------------------------
$recommendation

Note: Listed portions are estimated.
Refunds are grouped by the original payment date.
''';

                              await Clipboard.setData(
                                ClipboardData(text: report),
                              );

                              if (!mounted ||
                                  !dialogContext.mounted) {
                                return;
                              }

                              Navigator.pop(dialogContext);

                              ScaffoldMessenger.of(context)
                                  .showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Report summary copied successfully!',
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.copy_outlined,
                              size: 19,
                            ),
                            label: const Text('Copy Summary'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: textColor,
                              foregroundColor: Colors.white,
                              padding:
                              const EdgeInsets.symmetric(
                                vertical: 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius.circular(10),
                              ),
                              textStyle: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  MerchantFinancialSummary get _financialSummary {
    return _analyticsService.calculateFinancialSummary(
      _filteredData,
    );
  }
  List<PaymentChannelAnalytics> get _paymentChannels {
    return _analyticsService.calculatePaymentChannels(
      _filteredData,
    );
  }

  // Main Reporting & Analytics content.
  Widget _buildAnalyticsContent(
      MerchantAnalyticsData data,
      ) {
    _filteredData = _getFilteredData(data);

// Recalculate figures using the selected filters.
    _summary = _analyticsService.calculateSummary(
      _filteredData,
    );

    return RefreshIndicator(
      onRefresh: _refreshAnalytics,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),

            const SizedBox(height: 20),

            _buildFilters(),

            const SizedBox(height: 22),

            _buildKpiCards(),

            const SizedBox(height: 22),

            _buildTabs(),

            const SizedBox(height: 18),

            _buildSelectedTab(),
          ],
        ),
      ),
    );
  }

  // Main screen.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: FutureBuilder<MerchantAnalyticsData>(
          future: _analyticsFuture,
          builder: (context, snapshot) {

            // Loading state.
            if (snapshot.connectionState ==
                ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(
                  color: primaryGreen,
                ),
              );
            }

            // Error state.
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 45,
                        color: Colors.red,
                      ),

                      const SizedBox(height: 12),

                      const Text(
                        'Unable to load Analytics',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        snapshot.error.toString(),
                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: 16),

                      ElevatedButton.icon(
                        onPressed: _refreshAnalytics,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Try Again'),
                      ),
                    ],
                  ),
                ),
              );
            }

            // Empty data state.
            if (!snapshot.hasData) {
              return const Center(
                child: Text(
                  'No Analytics data available.',
                ),
              );
            }

            // Display actual Analytics data.
            return _buildAnalyticsContent(snapshot.data!);
          },
        ),
      ),
    );
  }
}
