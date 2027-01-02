import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/admin_service.dart';
import '../services/halal_cert_service.dart';
import '../services/role_service.dart';

class MerchantProfileScreen extends StatefulWidget {
  const MerchantProfileScreen({super.key});

  @override
  State<MerchantProfileScreen> createState() => _MerchantProfileScreenState();
}

class _MerchantProfileScreenState extends State<MerchantProfileScreen> {
  Map<String, dynamic> _profile = {};
  String _approvalStatus = 'pending';
  bool _isLoading = true;

  String? _halalPath;
  String? _hygienePath;
  String _halalStatus = 'approved';
  String? _halalNote;
  String? _halalFileName;
  bool _uploadingHalal = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final profile = await RoleService.getUserProfile();
    final status = await RoleService.getMerchantApprovalStatus();

    String? halalPath;
    String? hygienePath;
    String halalStatus = 'approved';
    String? halalNote;
    String? halalFileName;
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid != null) {
        final docs = await Supabase.instance.client
            .from('merchant_documents')
            .select()
            .eq('user_id', uid)
            .maybeSingle();
        halalPath = docs?['halal_cert_path'] as String?;
        hygienePath = docs?['hygiene_cert_path'] as String?;
        halalStatus = (docs?['halal_cert_status'] as String?) ?? 'approved';
        halalNote = docs?['halal_review_note'] as String?;
        halalFileName = docs?['halal_file_name'] as String?;
      }
    } catch (e) {
      debugPrint('Could not load certificate files: $e');
    }

    if (mounted) {
      setState(() {
        _profile = profile;
        _approvalStatus = status;
        _halalPath = (halalPath != null && halalPath.isNotEmpty) ? halalPath : null;
        _hygienePath =
            (hygienePath != null && hygienePath.isNotEmpty) ? hygienePath : null;
        _halalStatus = halalStatus;
        _halalNote = halalNote;
        _halalFileName = halalFileName;
        _isLoading = false;
      });
    }
  }

  Future<void> _openCertificate(String path) async {
    final url = await AdminService.getCertificateUrl(path);
    var opened = false;
    if (url != null) {
      try {
        opened = await launchUrl(
          Uri.parse(url),
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {}
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('Could not open the file. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF1B5E37);

    final businessName = (_profile['business_name'] ?? 'Kafe Lestari FTMK UTeM')
        .toString();
    final ownerName =
        (_profile['owner_name'] ??
                _profile['full_name'] ??
                'En. Razak Bin Osman')
            .toString();
    final campusHub =
        (_profile['campus_hub'] ?? 'UTeM Kampus Induk (Durian Tunggal)')
            .toString();
    final ssmNo =
        (_profile['ssm_number'] ?? _profile['ssm_no'] ?? '002981842-T')
            .toString();
    final hygieneFileName = (_profile['hygiene_cert'] ?? '').toString().trim();
    final phone =
        (_profile['phone'] ?? _profile['phone_number'] ?? '').toString().trim();
    final email = (_profile['email'] ?? '').toString().trim();

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        title: const Text(
          'Merchant Store Profile',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryColor))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Official F&B credentials and UTeM campus verification record.',
                    style: TextStyle(fontSize: 13, color: Colors.grey),
                  ),
                  const SizedBox(height: 18),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                businessName,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _approvalStatus == 'approved'
                                    ? Colors.green.shade50
                                    : Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _approvalStatus == 'approved'
                                      ? Colors.green.shade200
                                      : Colors.orange.shade200,
                                ),
                              ),
                              child: Text(
                                _approvalStatus == 'approved'
                                    ? 'Verified'
                                    : (_approvalStatus == 'rejected'
                                          ? 'Rejected'
                                          : 'Pending'),
                                style: TextStyle(
                                  color: _approvalStatus == 'approved'
                                      ? primaryColor
                                      : Colors.orange.shade800,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'PIC: $ownerName',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          campusHub,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: const [
                            Icon(
                              Icons.verified_user_outlined,
                              size: 18,
                              color: primaryColor,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Compliance & Food Safety Credentials',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        _buildInfoRow('SSM Business No:', ssmNo),
                        const Divider(height: 20),
                        _buildHalalRow(),
                        const Divider(height: 20),
                        _buildHygieneRow(
                          hygieneFileName.isNotEmpty
                              ? hygieneFileName
                              : 'hygiene.pdf',
                        ),
                        const Divider(height: 24),
                        Row(
                          children: [
                            const Icon(
                              Icons.phone_outlined,
                              size: 16,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              phone.isNotEmpty ? phone : 'Not provided',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(
                              Icons.email_outlined,
                              size: 16,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              email.isNotEmpty ? email : 'Not provided',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 18,
                              color: Colors.orange.shade800,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Operational Policy (Self-Pickup Only)',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Colors.orange.shade900,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'For proposal constraints, SecondPlate functions strictly on a self-pickup model to avoid 35% delivery commission fees and keep food fresh. Please keep reserved bags labeled at your collection counter.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.orange.shade900,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),

                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.grey.shade400),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => RoleService.signOut(context),
                      child: const Text(
                        'Sign Out / Switch Account',
                        style: TextStyle(
                          color: Colors.black87,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
    );
  }

  Future<void> _uploadHalal() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true,
    );
    if (result == null || result.files.single.bytes == null) return;

    setState(() => _uploadingHalal = true);
    try {
      await HalalCertService.submit(
        result.files.single.bytes!,
        result.files.single.name,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('Sent to admin for review'),
            backgroundColor: Color(0xFF1B5E37),
          ),
        );
      await _loadProfile();
    } catch (e) {
      debugPrint('Halal upload failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('Upload failed. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
    } finally {
      if (mounted) setState(() => _uploadingHalal = false);
    }
  }

  Widget _smallButton(String text, VoidCallback onTap, MaterialColor color) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.shade50,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.shade200),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: color.shade700,
          ),
        ),
      ),
    );
  }

  Widget _buildHalalRow() {
    final path = _halalPath;
    final status = _halalStatus;
    final signupName = (_profile['halal_status'] ?? '').toString().trim();
    final fileName = (_halalFileName ?? '').isNotEmpty
        ? _halalFileName!
        : (signupName.isNotEmpty ? signupName : 'halal.pdf');

    if (_uploadingHalal) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'JAKIM Halal Cert',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
          ),
          Text(
            'Uploading...',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ],
      );
    }

    if (path == null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'JAKIM Halal Cert',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
          ),
          Row(
            children: [
              Text(
                'Not provided',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
              ),
              const SizedBox(width: 8),
              _smallButton('Upload', _uploadHalal, Colors.green),
            ],
          ),
        ],
      );
    }

    String statusText;
    MaterialColor statusColor;
    switch (status) {
      case 'pending':
        statusText = 'Pending';
        statusColor = Colors.orange;
        break;
      case 'rejected':
        statusText = 'Rejected';
        statusColor = Colors.red;
        break;
      default:
        statusText = 'Approved';
        statusColor = Colors.green;
    }

    return _docRow(
      label: 'JAKIM Halal Cert',
      fileName: fileName,
      chipText: statusText,
      chipColor: statusColor,
      onTap: () => _showDocSheet(
        title: 'JAKIM Halal Cert',
        fileName: fileName,
        path: path,
        statusText: status == 'pending'
            ? 'Pending review'
            : statusText,
        statusColor: statusColor,
        note: status == 'rejected' ? _halalNote : null,
        canReupload: status == 'rejected',
      ),
    );
  }

  Widget _buildHygieneRow(String fileName) {
    final path = _hygienePath;
    if (path == null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Premises Hygiene Cert',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
          ),
          Text(
            'Not provided',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
          ),
        ],
      );
    }
    return _docRow(
      label: 'Premises Hygiene Cert',
      fileName: fileName,
      chipText: 'Uploaded',
      chipColor: Colors.green,
      onTap: () => _showDocSheet(
        title: 'Premises Hygiene Cert',
        fileName: fileName,
        path: path,
        statusText: 'Uploaded',
        statusColor: Colors.green,
        note: null,
        canReupload: false,
      ),
    );
  }

  Widget _docRow({
    required String label,
    required String fileName,
    required String chipText,
    required MaterialColor chipColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: chipColor.shade50,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                chipText,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: chipColor.shade800,
                ),
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.chevron_right, size: 20, color: Colors.grey.shade500),
          ],
        ),
      ),
    );
  }

  void _showDocSheet({
    required String title,
    required String fileName,
    required String path,
    required String statusText,
    required MaterialColor statusColor,
    required String? note,
    required bool canReupload,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 4),
                Text(
                  fileName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: statusColor.shade700,
                  ),
                ),
                if ((note ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Reason: $note',
                    style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _openCertificate(path);
                        },
                        child: const Text('View'),
                      ),
                    ),
                    if (canReupload) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1B5E37),
                          ),
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            _uploadHalal();
                          },
                          child: const Text(
                            'Upload again',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoRow(
    String label,
    String value, {
    String? trailingBadge,
    bool highlightBadge = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        if (trailingBadge != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: Text(
              trailingBadge,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.blue.shade700,
              ),
            ),
          )
        else if (highlightBadge)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1B5E37),
              ),
            ),
          )
        else
          Text(
            value,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
      ],
    );
  }
}