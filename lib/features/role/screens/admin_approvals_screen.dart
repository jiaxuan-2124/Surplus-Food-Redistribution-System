import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/admin_service.dart';
import '../services/halal_cert_service.dart';
import 'admin_halal_requests_screen.dart';

class AdminApprovalsScreen extends StatefulWidget {
  final VoidCallback? onPendingCountChanged;
  const AdminApprovalsScreen({super.key, this.onPendingCountChanged});

  @override
  State<AdminApprovalsScreen> createState() => _AdminApprovalsScreenState();
}

class _AdminApprovalsScreenState extends State<AdminApprovalsScreen> {
  String _selectedFilter = 'All'; // 'All', 'Pending', 'Approved', 'Rejected'
  List<Map<String, dynamic>> _merchants = [];
  bool _isLoading = true;
  int _halalPending = 0;
  final Set<String> _processingIds = {};

  @override
  void initState() {
    super.initState();
    _loadMerchants();
    _loadHalalCount();
  }

  Future<void> _loadHalalCount() async {
    try {
      final rows = await HalalCertService.listRequests();
      if (mounted) setState(() => _halalPending = rows.length);
    } catch (_) {}
  }

  Future<void> _loadMerchants() async {
    setState(() => _isLoading = true);
    final data = await AdminService.fetchMerchants();
    if (mounted) {
      setState(() {
        _merchants = data;
        _isLoading = false;
      });
      widget.onPendingCountChanged?.call();
      _loadHalalCount();
    }
  }

  int get _pendingCount =>
      _merchants.where((m) => m['approval_status'] == 'pending').length;

  List<Map<String, dynamic>> get _filteredMerchants {
    if (_selectedFilter == 'All') return _merchants;
    final target = _selectedFilter.toLowerCase();
    return _merchants.where((m) => m['approval_status'] == target).toList();
  }

  static const List<String> _rejectionPresets = [
    'Premises Hygiene Certificate is expired',
    'Premises Hygiene Certificate is blurry or unreadable',
    'Wrong document uploaded for Hygiene Certificate',
    'Store name or SSM number does not match certificate',
    'Incomplete or invalid store details',
  ];

  Future<String?> _promptRejectionReason(String businessName) async {
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Reject Merchant Application',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tell $businessName why their application was rejected so they know what to fix when re-applying.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade700,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Quick Reasons:',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _rejectionPresets.map((preset) {
                      final isSelected = reasonCtrl.text.trim() == preset;
                      return InkWell(
                        onTap: () =>
                            setDialogState(() => reasonCtrl.text = preset),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.red.shade50
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? Colors.red.shade400
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Text(
                            preset,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: isSelected
                                  ? Colors.red.shade700
                                  : Colors.black87,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: reasonCtrl,
                    maxLines: 3,
                    style: const TextStyle(fontSize: 13),
                    onChanged: (_) => setDialogState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Feedback for Merchant *',
                      hintText: 'Explain what needs to be fixed...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().length < 5)
                        ? 'Please enter a clear rejection reason'
                        : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(ctx, reasonCtrl.text.trim());
                }
              },
              child: const Text(
                'Confirm Reject',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _updateStatus(
    Map<String, dynamic> merchant,
    String newStatus,
  ) async {
    final userId = merchant['user_id'] as String;
    final businessName = (merchant['business_name'] ?? 'Merchant Store').toString();

    String? rejectionReason;
    if (newStatus == 'rejected') {
      rejectionReason = await _promptRejectionReason(businessName);
      if (rejectionReason == null || !mounted) return;
    }

    setState(() => _processingIds.add(userId));

    final success = await AdminService.updateMerchantApproval(
      merchantUserId: userId,
      status: newStatus,
      businessName: businessName,
      businessAddress: merchant['campus_hub'] ?? 'UTeM Kampus Induk',
      rejectionReason: rejectionReason,
    );

    if (mounted) {
      setState(() => _processingIds.remove(userId));
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              newStatus == 'approved'
                  ? 'Merchant approved successfully!'
                  : newStatus == 'pending'
                      ? 'Merchant status reset to pending.'
                      : 'Merchant registration rejected.',
            ),
            backgroundColor: newStatus == 'approved'
                ? const Color(0xFF1B5E37)
                : newStatus == 'pending'
                    ? Colors.orange.shade800
                    : Colors.red,
          ),
        );
        _loadMerchants();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to update status. Check connection.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Opens a private certificate PDF using a temporary signed link.
  Future<void> _openCertificate(String path) async {
    final url = await AdminService.getCertificateUrl(path);
    if (!mounted) return;
    if (url == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open the certificate.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    final opened =
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No app found to open the PDF.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildDocRow(String label, String? path, {bool required = false}) {
    final hasFile = path != null && path.isNotEmpty;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        hasFile
            ? InkWell(
                onTap: () => _openCertificate(path),
                child: const Row(
                  children: [
                    Icon(
                      Icons.picture_as_pdf_outlined,
                      size: 14,
                      color: Colors.blue,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'View PDF',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ],
                ),
              )
            : Text(
                required ? 'Not uploaded' : 'Not provided',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: required ? Colors.red.shade700 : Colors.grey,
                ),
              ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF1B5E37);

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Page Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Merchant Onboarding & Approvals',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF111111),
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Open the uploaded JAKIM Halal and Hygiene certificates to verify each vendor before approving.',
                          style: TextStyle(fontSize: 13, color: Colors.grey, height: 1.3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Tooltip(
                    message: 'Halal certificate requests',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AdminHalalRequestsScreen(),
                          ),
                        );
                        _loadHalalCount();
                      },
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.grey.shade400),
                            ),
                            child: const Icon(
                              Icons.verified_outlined,
                              size: 22,
                              color: primaryGreen,
                            ),
                          ),
                          if (_halalPending > 0)
                            Positioned(
                              top: -6,
                              right: -6,
                              child: Container(
                                constraints: const BoxConstraints(
                                  minWidth: 18,
                                  minHeight: 18,
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 5),
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.rectangle,
                                  borderRadius: BorderRadius.all(Radius.circular(9)),
                                ),
                                child: Text(
                                  '$_halalPending',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Filter Segmented Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    _buildFilterTab('All'),
                    _buildFilterTab(
                      'Pending',
                      badgeCount: _pendingCount,
                    ),
                    _buildFilterTab('Approved'),
                    _buildFilterTab('Rejected'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Content List
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: primaryGreen),
                    )
                  : RefreshIndicator(
                      color: primaryGreen,
                      onRefresh: _loadMerchants,
                      child: _filteredMerchants.isEmpty
                          ? ListView(
                              children: [
                                SizedBox(
                                  height: MediaQuery.of(context).size.height * 0.4,
                                  child: Center(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.storefront_outlined,
                                          size: 54,
                                          color: Colors.grey.shade400,
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          'No ${_selectedFilter.toLowerCase()} merchants found',
                                          style: TextStyle(
                                            color: Colors.grey.shade600,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                              itemCount: _filteredMerchants.length,
                              itemBuilder: (context, index) {
                                return _buildMerchantCard(
                                  _filteredMerchants[index],
                                  primaryGreen,
                                );
                              },
                            ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterTab(String label, {int badgeCount = 0}) {
    final isSelected = _selectedFilter == label;
    const primaryGreen = Color(0xFF1B5E37);

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedFilter = label),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : [],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? Colors.black87 : Colors.grey.shade600,
                ),
              ),
              if (badgeCount > 0) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: const BoxDecoration(
                    color: primaryGreen,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMerchantCard(Map<String, dynamic> m, Color primaryGreen) {
    final status = (m['approval_status'] ?? 'pending').toString().toLowerCase();
    final isPending = status == 'pending';
    final isApproved = status == 'approved';
    final isRejected = status == 'rejected';
    final userId = m['user_id'] as String;
    final isProcessing = _processingIds.contains(userId);
    final hasHygiene = (m['hygiene_path'] ?? '').toString().isNotEmpty;

    Color badgeBg = Colors.orange.shade50;
    Color badgeText = Colors.orange.shade800;
    Color badgeBorder = Colors.orange.shade200;
    String badgeLabel = 'Pending';

    if (isApproved) {
      badgeBg = Colors.green.shade50;
      badgeText = primaryGreen;
      badgeBorder = Colors.green.shade200;
      badgeLabel = 'Approved';
    } else if (isRejected) {
      badgeBg = Colors.red.shade50;
      badgeText = Colors.red.shade700;
      badgeBorder = Colors.red.shade200;
      badgeLabel = 'Rejected';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Icon + Names + Badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: const Icon(
                  Icons.storefront_outlined,
                  color: Colors.grey,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m['business_name'] ?? 'Merchant Store',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Owner: ${m['owner_name']} · ${m['campus_hub']}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: badgeBorder),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: badgeText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Details List
          _buildRow('SSM Business No:', m['ssm_number'] ?? 'Not provided'),
          const SizedBox(height: 6),
          _buildDocRow('JAKIM Halal Cert:', m['halal_path']),
          const SizedBox(height: 6),
          _buildDocRow('Hygiene Certificate:', m['hygiene_path'],
              required: true),

          // Note banner if pending (shows merchant's justification if re-applied)
          if (isPending) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Note: ${m['note'] ?? 'Application submitted today. Awaiting admin review.'}',
                style: TextStyle(
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
            if (!hasHygiene) ...[
              const SizedBox(height: 8),
              Text(
                'Cannot approve: the hygiene certificate has not been uploaded.',
                style: TextStyle(fontSize: 11, color: Colors.red.shade700),
              ),
            ],
            const SizedBox(height: 14),

            // Action Buttons Row (Approve / Reject)
            isProcessing
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(8.0),
                      child: CircularProgressIndicator(color: Color(0xFF1B5E37)),
                    ),
                  )
                : Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryGreen,
                            disabledBackgroundColor: Colors.grey.shade300,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            elevation: 0,
                          ),
                          onPressed: hasHygiene
                              ? () => _updateStatus(m, 'approved')
                              : null,
                          icon: const Icon(Icons.check, size: 16, color: Colors.white),
                          label: const Text(
                            'Approve Merchant',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: Colors.grey.shade300),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          onPressed: () => _updateStatus(m, 'rejected'),
                          icon: const Icon(Icons.close, size: 16, color: Colors.black87),
                          label: const Text(
                            'Reject',
                            style: TextStyle(
                              color: Colors.black87,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ],
        ],
      ),
    );
  }

  Widget _buildRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: valueColor ?? Colors.black87,
          ),
        ),
      ],
    );
  }
}