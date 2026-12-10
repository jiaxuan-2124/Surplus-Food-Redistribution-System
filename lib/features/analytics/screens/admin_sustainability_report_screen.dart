import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/sustainability_report.dart';
import '../services/sustainability_report_service.dart';
import 'package:intl/intl.dart';
import '../services/sustainability_ai_service.dart';

class AdminSustainabilityReportScreen extends StatefulWidget {
  const AdminSustainabilityReportScreen({super.key});

  @override
  State<AdminSustainabilityReportScreen> createState() =>
      _AdminSustainabilityReportScreenState();
}

class _AdminSustainabilityReportScreenState
    extends State<AdminSustainabilityReportScreen> {
  final _reportService = SustainabilityReportService();
  final _aiService = SustainabilityAIService();

  late SustainabilityReport _report;

  bool _isGenerating = false;
  bool _copied = false;
  bool _hasReport = false;
  String _executiveSummary = ''; //Stores the summary displayed on the screen
  bool _isAiGenerated = false; //Identifies whether Gemini generated the summary
  String? _aiErrorMessage; //Stores a message when AI generation fails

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
  Future<void> _refreshReport({bool generateAI = false}) async {
    if (_isGenerating) return;

    setState(() {
      _isGenerating = true;
      _errorMessage = null;
      _aiErrorMessage = null;
    });

    try {
      // 1. Retrieve and calculate the latest database records.
      final report = await _reportService.generateReport();

      // 2. Prepare the normal summary as a backup.
      String summary = report.aiExecutiveSummary;
      bool aiGenerated = false;
      String? aiError;

      // 3. Generate AI summary when requested.
      if (generateAI) {
        debugPrint('AI DEBUG: Starting Gemini AI generation.');

        try {
          summary = await _aiService
              .generateSummary(report)
              .timeout(const Duration(seconds: 40));

          aiGenerated = true;

          debugPrint('AI DEBUG: Gemini summary received successfully.');
        } catch (e) {
          aiError =
          'AI summary is currently unavailable. '
              'Showing the system-generated summary instead.';

          debugPrint('AI DEBUG: Generation failed: $e');
        }
      } else {
        debugPrint('AI DEBUG: Using system-generated summary.');
      }
      // 4. Check whether the screen is still active.
      if (!mounted) return;

      // 5. Update the report displayed on the screen.
      setState(() {
        _report = report;
        _executiveSummary = summary;
        _isAiGenerated = aiGenerated;
        _aiErrorMessage = aiError;
        _hasReport = true;
        _isGenerating = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage =
        'Unable to load the sustainability report. '
            'Please try again.';

        _isGenerating = false;
      });

      debugPrint('Sustainability report failed: $e');
    }
  }
  // Format the report generation date.
  String _formatDate(DateTime date) {
    return DateFormat('dd MMM yyyy, h:mm a').format(date.toLocal());
  }

  // Copy the complete sustainability report.
  Future<void> _copyReport() async {
    final reportText = '''
SECONDPLATE SUSTAINABILITY & SDG REPORT
Generated: ${_formatDate(_report.generatedAt)}
Summary Source: ${_isAiGenerated ? 'Google Gemini AI' : 'SecondPlate System'}
Aligned with: UN SDG 12.3 & UN SDG 2 (Zero Hunger)

KEY PERFORMANCE METRICS:
- Total Food Rescued: ${_report.totalMealsRescued} portions
- Merchant Revenue Recovered: RM ${_report.merchantRevenueRM.toStringAsFixed(2)}
- Customer Living Cost Relief: RM ${_report.customerSavingsRM.toStringAsFixed(2)}
- Verified Pickup Rate: ${_report.eligibleReservedPortions == 0 ? 'N/A' : '${_report.collectionRatePercent.toStringAsFixed(1)}%'}
- Orders Missing Original Price: ${_report.missingOriginalPriceCount}

DATA SOURCE:
Results are calculated using SecondPlate system records.
Customer savings are based on available original food prices.

${_isAiGenerated
        ? 'AI-GENERATED EXECUTIVE SUMMARY:'
        : 'SYSTEM-GENERATED EXECUTIVE SUMMARY:'}
$_executiveSummary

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
                _buildDataNote(),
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
            onPressed: _isGenerating
                ? null
                : () => _refreshReport(generateAI: true),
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
                'System report measuring food redistribution, financial and community impact.',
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
          onPressed: _isGenerating
              ? null
              : () => _refreshReport(generateAI: true),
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

  // Four food redistribution, financial and performance cards.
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
                value: '${_report.totalMealsRescued} portions',
                label: 'Total Food Rescued',
                icon: Icons.restaurant_outlined,
                iconColor: green,
                iconBackground: const Color(0xFFECFDF5),
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _MetricCard(
                value: 'RM ${_report.merchantRevenueRM.toStringAsFixed(2)}',
                label: 'Merchant Revenue Recovered',
                icon: Icons.storefront_outlined,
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
  // Explain the source of the report calculations.
  Widget _buildDataNote() {
    return const Text(
      'Results are calculated using system reservation, payment '
          'and verified pickup records. Customer savings use '
          'available original food prices.',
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

              // Display the correct summary title.
              Expanded(
                child: Text(
                  _isAiGenerated
                      ? 'AI-Generated Sustainability Executive Summary'
                      : 'Sustainability Executive Summary',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              // Copy Report button.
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

          // Display the latest executive summary.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFE2E8F0),
              ),
            ),
            child: Text(
              _executiveSummary,
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF475569),
                height: 1.5,
              ),
            ),
          ),

          // Display a warning only when AI generation fails.
          if (_aiErrorMessage != null) ...[
            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.orange.shade200,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.orange.shade800,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _aiErrorMessage!,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.orange.shade900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 10),

          // Display the report generation date.
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'Generated on: ${_formatDate(_report.generatedAt)}',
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