import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sustainability_report.dart';

class SustainabilityReportService {
  final SupabaseClient _supabase = Supabase.instance.client;

  static const String swCorpBenchmarkNote =
      'SWCorp Malaysia reported that food waste made up about 36% '
      'of landfill waste in its 2021 study of 27 landfills. Of that '
      'food waste, 24% was classified as avoidable. Historical '
      'national estimates also reported around 17,000 tonnes of food '
      'waste daily. SecondPlate aims to reduce edible surplus food '
      'waste through discounted food listings and free food assistance. '
      'These figures are historical benchmark context, not live data.';

  // 1. Retrieve all records using pagination.
  Future<List<Map<String, dynamic>>> _fetchRecords(
    String table,
    String columns,
    String orderColumn,
  ) async {
    const pageSize = 500;
    final records = <Map<String, dynamic>>[];
    int offset = 0;

    while (true) {
      final response = await _supabase
          .from(table)
          .select(columns)
          .order(orderColumn)
          .range(offset, offset + pageSize - 1);

      records.addAll(response);

      if (response.length < pageSize) break;
      offset += pageSize;
    }

    return records;
  }

  // 2. Retrieve actual system data and generate the report.
  Future<SustainabilityReport> generateReport() async {
    if (_supabase.auth.currentUser == null) {
      throw Exception('No logged-in user found.');
    }

    final isAdmin = await _supabase.rpc('is_admin');

    if (isAdmin != true) {
      throw Exception('Administrator access required.');
    }

    final results = await Future.wait([
      _fetchRecords(
        'food_listings',
        'listing_id, original_price',
        'listing_id',
      ),
      _fetchRecords(
        'reservations',
        'reservation_id, listing_id, quantity, total_price, reservation_status',
        'reservation_id',
      ),
      _fetchRecords(
        'payment',
        'payment_id, reservation_id, amount, payment_status',
        'payment_id',
      ),
      _fetchRecords(
        'pick_up_verification',
        'reservation_id, verification_status, verified_at',
        'reservation_id',
      ),
    ]);

    final listings = results[0];
    final reservations = results[1];
    final payments = results[2];
    final verifications = results[3];

    // Match related database records.
    final listingMap = {
      for (final listing in listings) listing['listing_id'].toString(): listing,
    };

    final verifiedReservationIds = {
      for (final verification in verifications)
        if (_status(verification['verification_status']) == 'verified' &&
            verification['verified_at'] != null)
          verification['reservation_id'].toString(),
    };

    final paymentsByReservation = <String, List<Map<String, dynamic>>>{};

    for (final payment in payments) {
      final id = payment['reservation_id'].toString();
      paymentsByReservation.putIfAbsent(id, () => []).add(payment);
    }

    int rescuedPortions = 0;
    int eligibleReservedPortions = 0;
    int missingOriginalPriceCount = 0;

    double customerSavings = 0;
    double merchantRevenue = 0;

    // 3. Calculate food redistribution and financial impact.
    for (final reservation in reservations) {
      final status = _status(reservation['reservation_status']);

      if (status == 'cancelled') continue;

      final quantity = (reservation['quantity'] as num?)?.toInt() ?? 0;

      if (quantity <= 0) continue;

      eligibleReservedPortions += quantity;

      final reservationId = reservation['reservation_id'].toString();

      final listing = listingMap[reservation['listing_id'].toString()];

      final isVerified = verifiedReservationIds.contains(reservationId);

      if (!isVerified) continue;

      rescuedPortions += quantity;

      // Retrieve successful payments for this reservation.
      final relatedPayments = paymentsByReservation[reservationId] ?? [];

      double paidAmount = 0;
      bool isPaid = false;

      for (final payment in relatedPayments) {
        if (_status(payment['payment_status']) == 'paid') {
          paidAmount += (payment['amount'] as num?)?.toDouble() ?? 0.0;
          isPaid = true;
        }
      }

      if (isPaid) merchantRevenue += paidAmount;

      if (listing == null) {
        missingOriginalPriceCount++;
        continue;
      }

      final reservationTotal = (reservation['total_price'] as num?)?.toDouble();

      final isFree = reservationTotal == 0;

      if (!isFree && !isPaid) continue;

      final originalPrice = (listing['original_price'] as num?)?.toDouble();

      // Do not invent savings when original prices are missing.
      if (originalPrice == null || originalPrice <= 0) {
        missingOriginalPriceCount++;
        continue;
      }

      final normalTotal = originalPrice * quantity;
      final actualPaid = isFree ? 0.0 : paidAmount;

      customerSavings += (normalTotal - actualPaid)
          .clamp(0.0, normalTotal)
          .toDouble();
    }

    // 4. Calculate verified pickup rate.
    final pickupRate = eligibleReservedPortions == 0
        ? 0.0
        : rescuedPortions / eligibleReservedPortions * 100;

    // 5. Generate the executive summary.
    final summary = _generateExecutiveSummary(
      rescuedPortions: rescuedPortions,
      pickupRate: pickupRate,
      eligibleReservedPortions: eligibleReservedPortions,
      customerSavings: customerSavings,
      merchantRevenue: merchantRevenue,
      missingOriginalPriceCount: missingOriginalPriceCount,
    );

    return SustainabilityReport(
      totalMealsRescued: rescuedPortions,
      customerSavingsRM: customerSavings,
      merchantRevenueRM: merchantRevenue,
      collectionRatePercent: pickupRate,
      eligibleReservedPortions: eligibleReservedPortions,
      missingOriginalPriceCount: missingOriginalPriceCount,
      aiExecutiveSummary: summary,
      swCorpBenchmarkNote: swCorpBenchmarkNote,
      generatedAt: DateTime.now(),
    );
  }

  // Normalise database status values.
  String _status(dynamic value) => value?.toString().trim().toLowerCase() ?? '';

  // 6. Generate a data-driven summary (not a live AI API).
  String _generateExecutiveSummary({
    required int rescuedPortions,
    required double pickupRate,
    required int eligibleReservedPortions,
    required double customerSavings,
    required double merchantRevenue,
    required int missingOriginalPriceCount,
  }) {
    if (rescuedPortions == 0) {
      final pickupText = eligibleReservedPortions == 0
          ? 'not available'
          : '0.0%';

      return 'SecondPlate has not recorded any verified food collections yet. '
          'Merchant revenue recovered is RM 0.00, while recorded customer '
          'living cost relief is RM 0.00. '
          'The verified pickup rate is $pickupText. '
          'Food redistribution and financial impact will be updated '
          'when verified customer pickups are recorded.';
    }

    final pickupText = eligibleReservedPortions == 0
        ? 'not available'
        : '${pickupRate.toStringAsFixed(1)}%';

    final savingsNote = missingOriginalPriceCount > 0
        ? ' Customer savings exclude orders without available original prices.'
        : '';

    return 'SecondPlate has successfully redistributed $rescuedPortions '
        'portions of surplus food through verified customer pickups. '
        'Participating merchants recovered RM '
        '${merchantRevenue.toStringAsFixed(2)} from collected paid orders, '
        'while customers saved RM ${customerSavings.toStringAsFixed(2)} '
        'compared with recorded original food prices. '
        'The system recorded a verified pickup rate of $pickupText. '
        'These results demonstrate SecondPlate’s contribution to '
        'surplus food redistribution, affordable food access, '
        'and merchant financial recovery.$savingsNote';
  }
}
