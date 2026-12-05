
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/sustainability_report.dart';

class SustainabilityReportService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Prototype environmental estimation factors.
  static const double foodWeightPerPortionKg = 0.42;
  static const double methanePerKgFood = 34 / 907;
  static const double methaneGwp100 = 27.0;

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
        'listing_id, price, original_price, donation',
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
      for (final listing in listings)
        listing['listing_id'].toString(): listing,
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

    // 3. Calculate environmental and financial impact.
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
      final relatedPayments =
          paymentsByReservation[reservationId] ?? [];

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

      final reservationTotal =
      (reservation['total_price'] as num?)?.toDouble();

      final isFree = reservationTotal == 0;

      if (!isFree && !isPaid) continue;

      final originalPrice =
      (listing['original_price'] as num?)?.toDouble();

      // Do not invent savings when original prices are missing.
      if (originalPrice == null || originalPrice <= 0) {
        missingOriginalPriceCount++;
        continue;
      }

      final normalTotal = originalPrice * quantity;
      final actualPaid = isFree ? 0.0 : paidAmount;

      customerSavings +=
          (normalTotal - actualPaid).clamp(0.0, normalTotal).toDouble();
    }

    // 4. Calculate environmental estimates.
    final foodKgSaved = rescuedPortions * foodWeightPerPortionKg;
    final methaneKg = foodKgSaved * methanePerKgFood;
    final co2eKg = methaneKg * methaneGwp100;

    final pickupRate = eligibleReservedPortions == 0
        ? 0.0
        : rescuedPortions / eligibleReservedPortions * 100;

    // 5. Generate the executive summary.
    final summary = _generateExecutiveSummary(
      rescuedPortions: rescuedPortions,
      foodKgSaved: foodKgSaved,
      pickupRate: pickupRate,
      eligibleReservedPortions: eligibleReservedPortions,
      customerSavings: customerSavings,
      merchantRevenue: merchantRevenue,
      missingOriginalPriceCount: missingOriginalPriceCount,
    );

    return SustainabilityReport(
      totalMealsRescued: rescuedPortions,
      totalFoodKgSaved: foodKgSaved,
      methaneAvoidedKg: methaneKg,
      co2EquivalentAvoidedKg: co2eKg,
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
  String _status(dynamic value) =>
      value?.toString().trim().toLowerCase() ?? '';

  // 6. Generate a data-driven summary (not a live AI API).
  String _generateExecutiveSummary({
    required int rescuedPortions,
    required double foodKgSaved,
    required double pickupRate,
    required int eligibleReservedPortions,
    required double customerSavings,
    required double merchantRevenue,
    required int missingOriginalPriceCount,
  }) {
    if (rescuedPortions == 0) {
      return 'SecondPlate has not recorded any verified food collections yet. '
          'Environmental and financial impact will be calculated once '
          'customers successfully collect their reserved food. '
          'The report will reflect the latest available system records '
          'whenever it is refreshed.';
    }

    final pickupText = eligibleReservedPortions == 0
        ? 'not available'
        : '${pickupRate.toStringAsFixed(1)}%';

    final savingsNote = missingOriginalPriceCount > 0
        ? ' Customer savings exclude orders without available original prices.'
        : '';

    return 'SecondPlate has successfully redistributed $rescuedPortions '
        'portions of surplus food, potentially diverting an estimated '
        '${foodKgSaved.toStringAsFixed(2)} kg from landfill. '
        'The system recorded a verified pickup rate of $pickupText, '
        'helping customers save an estimated RM '
        '${customerSavings.toStringAsFixed(2)} while participating '
        'merchants recovered RM ${merchantRevenue.toStringAsFixed(2)} '
        'from collected paid orders. These results demonstrate '
        'SecondPlate’s contribution to food waste reduction, '
        'affordable food access and SME sustainability.$savingsNote';
  }
}
