class SustainabilityReport {
  // Food redistribution impact
  final int totalMealsRescued;

  // Social and financial impact
  final double customerSavingsRM;
  final double merchantRevenueRM;

  // System performance
  final double collectionRatePercent;
  final int eligibleReservedPortions;
  final int missingOriginalPriceCount;

  // Report content
  final String aiExecutiveSummary;
  final String swCorpBenchmarkNote;
  final DateTime generatedAt;

  const SustainabilityReport({
    this.totalMealsRescued = 0,
    this.customerSavingsRM = 0,
    this.merchantRevenueRM = 0,
    this.collectionRatePercent = 0,
    this.eligibleReservedPortions = 0,
    this.missingOriginalPriceCount = 0,
    this.aiExecutiveSummary = '',
    this.swCorpBenchmarkNote = '',
    required this.generatedAt,
  });
}