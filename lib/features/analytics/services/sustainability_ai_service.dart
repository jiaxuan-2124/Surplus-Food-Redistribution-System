import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sustainability_report.dart';

class SustainabilityAIService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Generate an AI summary using calculated report metrics.
  Future<String> generateSummary(SustainabilityReport report) async {
    final response = await _supabase.functions.invoke(
      'generate-sustainability-report',
      body: {
        'totalMealsRescued': report.totalMealsRescued,
        'merchantRevenueRM': report.merchantRevenueRM,
        'customerSavingsRM': report.customerSavingsRM,
        'collectionRatePercent': report.collectionRatePercent,
        'eligibleReservedPortions': report.eligibleReservedPortions,
        'missingOriginalPriceCount': report.missingOriginalPriceCount,
      },
    );

    final data = response.data;

    if (response.status != 200 ||
        data is! Map ||
        data['summary'] is! String ||
        (data['summary'] as String).trim().isEmpty) {
      throw Exception('Unable to generate AI summary.');
    }

    return (data['summary'] as String).trim();
  }
}
