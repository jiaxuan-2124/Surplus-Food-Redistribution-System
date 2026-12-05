import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/sustainability_report.dart';
import '../services/sustainability_report_service.dart';

class AdminSustainabilityReportScreen extends StatefulWidget {
  const AdminSustainabilityReportScreen({super.key});

  @override
  State<AdminSustainabilityReportScreen> createState() =>
      _AdminSustainabilityReportScreenState();
}

class _AdminSustainabilityReportScreenState
    extends State<AdminSustainabilityReportScreen> {
  final SustainabilityReportService _reportService =
  SustainabilityReportService();

  late SustainabilityReport _report;

  bool _isGenerating = false;
  bool _copied = false;
  bool _hasReport = false;

  String? _errorMessage;

  static const Color green = Color(0xFF059669);
  static const Color darkGreen = Color(0xFF047857);
  static const Color background = Color(0xFFF7F9FA);
  static const Color navy = Color(0xFF111827);

  @override
  void initState() {
    super.initState();
    _refreshReport();
  }

  // Retrieve the latest database records and refresh the report.
  Future<void> _refreshReport() async {
    if (_isGenerating) return;

    setState(() {
      _isGenerating = true;
      _errorMessage = null;
    });

    try {
      final newReport = await _reportService.generateReport();

      if (!mounted) return;

      setState(() {
        _report = newReport;
        _hasReport = true;
      });
    } catch (e) {
      if (!mounted) return;

      debugPrint('Sustainability Report Error: $e');

      setState(() {
        _errorMessage = 'Unable to load the sustainability report. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  // Copy the complete sustainability report.
  Future<void> _copyReport() async {
    final reportText = '''
SECONDPLATE ENVIRONMENTAL & SUSTAINABILITY REPORT
Generated: ${_report.generatedAt}
Aligned with: UN SDG 12.3 & UN SDG 2 (Zero Hunger)

KEY PERFORMANCE METRICS:
- Total Meals Rescued: ${_report.totalMealsRescued} portions
- Organic Food Diverted from Landfills: ${_report.totalFoodKgSaved.toStringAsFixed(2)} kg
- Methane (CH4) Emissions Avoided: ${_report.methaneAvoidedKg.toStringAsFixed(2)} kg
- CO2 Equivalent Avoided: ${_report.co2EquivalentAvoidedKg.toStringAsFixed(2)} kg
- Customer Living Cost Savings: RM ${_report.customerSavingsRM.toStringAsFixed(2)}
- Merchant Revenue Recovered: RM ${_report.merchantRevenueRM.toStringAsFixed(2)}
- Verified Pickup Rate: ${_report.eligibleReservedPortions == 0 ? 'N/A' : '${_report.collectionRatePercent.toStringAsFixed(1)}%'}
- Orders Missing Original Price: ${_report.missingOriginalPriceCount}
- Environmental figures are estimated using prototype conversion factors.

EXECUTIVE SUMMARY:
${_report.aiExecutiveSummary}

SWCORP MALAYSIA BENCHMARK:
${_report.swCorpBenchmarkNote}
''';

    await Clipboard.setData(ClipboardData(text: reportText));

    if (!mounted) return;

    setState(() => _copied = true);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sustainability report copied!')),
    );

    await Future.delayed(const Duration(seconds: 2));

    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 18),

              // Display loading progress.
              if (_isGenerating && !_hasReport)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 60),
                  child: Center(
                    child: CircularProgressIndicator(color: green),
                  ),
                ),

              // Display an error instead of incorrect zero values.
              if (_errorMessage != null)
                _buildErrorState(),

              // Preserve the original report design.
              if (_hasReport && _errorMessage == null) ...[
                _buildMetricCards(),
                const SizedBox(height: 8),
                _buildEstimationNote(),
                const SizedBox(height: 16),
                _buildBenchmarkCard(),
                const SizedBox(height: 16),
                _buildExecutiveSummaryCard(),
              ],
            ],
          ),
        ),
      ),
    );
  }
  // Display a retry option when database retrieval fails.
  Widget _buildErrorState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline,
            color: Colors.redAccent,
            size: 40,
          ),
          const SizedBox(height: 12),
          Text(
            _errorMessage ?? 'Unable to load report.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _isGenerating ? null : _refreshReport,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
  // Screen title and refresh button.
  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sustainability & SDG Analytics',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF111827),
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'System report measuring environmental and community food redistribution impact.',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.blueGrey,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        ElevatedButton.icon(
          onPressed: _isGenerating ? null : _refreshReport,
          icon: Icon(
            Icons.auto_awesome,
            size: 14,
          ),
          label: Text(
            _isGenerating ? 'Analyzing...' : 'Refresh AI Report',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: green,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 10,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    );
  }

  // Four environmental, social and operational impact cards.
  Widget _buildMetricCards() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 10) / 2;

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SizedBox(
              width: cardWidth,
              child: _MetricCard(
                value: '${_report.totalFoodKgSaved.toStringAsFixed(1)} kg',
                label: 'Food Diverted from Landfill',
                icon: Icons.eco_outlined,
                iconColor: green,
                iconBackground: const Color(0xFFECFDF5),
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _MetricCard(
                value: '${_report.methaneAvoidedKg.toStringAsFixed(2)} kg',
                label: 'Methane (CH4) Averted',
                icon: Icons.public,
                iconColor: const Color(0xFF0D9488),
                iconBackground: const Color(0xFFF0FDFA),
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _MetricCard(
                value: 'RM ${_report.customerSavingsRM.toStringAsFixed(2)}',
                label: 'Customer Living Cost Relief',
                icon: Icons.attach_money,
                iconColor: const Color(0xFFD97706),
                iconBackground: const Color(0xFFFFFBEB),
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _MetricCard(
                value: _report.eligibleReservedPortions == 0
                    ? 'N/A'
                    : '${_report.collectionRatePercent.toStringAsFixed(1)}%',
                label: 'Verified Pickup Rate',
                icon: Icons.workspace_premium_outlined,
                iconColor: const Color(0xFF2563EB),
                iconBackground: const Color(0xFFEFF6FF),
              ),
            ),
          ],
        );
      },
    );
  }
  // Explain that environmental figures are estimates.
  Widget _buildEstimationNote() {
    return const Text(
      'Environmental figures are estimates based on '
          'verified food collections and conversion factors.',
      style: TextStyle(
        fontSize: 11,
        color: Colors.grey,
        height: 1.4,
      ),
    );
  }
  // SWCorp national benchmark context.
  Widget _buildBenchmarkCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: navy,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.trending_up, color: Colors.amber, size: 16),
              SizedBox(width: 7),
              Expanded(
                child: Text(
                  'SWCorp Malaysia Benchmark Context (17,000 Tonnes Daily)',
                  style: TextStyle(
                    color: Colors.amber,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _report.swCorpBenchmarkNote,
            style: const TextStyle(
              color: Color(0xFFD1D5DB),
              fontSize: 11,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // Summary card with copy-report action.
  Widget _buildExecutiveSummaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome,
                size: 15,
                color: green,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'AI-Generated Environmental Executive Summary',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _copyReport,
                icon: Icon(
                  _copied ? Icons.check : Icons.copy,
                  size: 13,
                ),
                label: Text(
                  _copied ? 'Copied' : 'Copy Report',
                  style: const TextStyle(fontSize: 10),
                ),
                style: TextButton.styleFrom(
                  backgroundColor: const Color(0xFFECFDF5),
                  foregroundColor: darkGreen,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  minimumSize: Size.zero,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(
              _report.aiExecutiveSummary,
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF475569),
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'Generated for BITU 3923 Workshop 2 Evaluation · '
                  'Date: ${_report.generatedAt.toLocal()}',
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 9,
                color: Colors.grey,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Reusable KPI card.
class _MetricCard extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color iconColor;
  final Color iconBackground;

  const _MetricCard({
    required this.value,
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBackground,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Colors.blueGrey,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}