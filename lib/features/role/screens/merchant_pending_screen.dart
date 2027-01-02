import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../auth/screens/login_screen.dart';
import '../services/role_service.dart';
import '../../auth/utils/phone_utils.dart';
import '../../auth/utils/ssm_utils.dart';

class MerchantPendingScreen extends StatefulWidget {
  final String status;
  const MerchantPendingScreen({super.key, required this.status});

  @override
  State<MerchantPendingScreen> createState() => _MerchantPendingScreenState();
}

class _MerchantPendingScreenState extends State<MerchantPendingScreen> {
  late String _currentStatus;
  String? _rejectionReason;
  Timer? _statusPollTimer;

  static const List<String> _campusHubs = [
    'UTeM Kampus Induk (Durian Tunggal)',
    'UTeM Kampus Teknologi (Ayer Keroh)',
  ];

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.status;
    _loadRejectionReason();
    _startPollingIfNeeded();
  }

  Future<void> _loadRejectionReason() async {
    try {
      final details = await RoleService.getMerchantDetails();
      final rawDesc = details['business_description']?.toString().trim() ?? '';
      String? reason;
      if (rawDesc.startsWith('{') && rawDesc.endsWith('}')) {
        final decoded = jsonDecode(rawDesc);
        if (decoded is Map) {
          final r = (decoded['rejection_reason'] ?? '').toString().trim();
          if (r.isNotEmpty) reason = r;
        }
      }
      if (mounted) {
        setState(() => _rejectionReason = reason);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _statusPollTimer?.cancel();
    super.dispose();
  }

  void _startPollingIfNeeded() {
    _statusPollTimer?.cancel();
    _statusPollTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (!mounted || _currentStatus == 'approved') return;
      final latest = await RoleService.getMerchantApprovalStatus();
      if (!mounted) return;
      if (latest != _currentStatus) {
        setState(() => _currentStatus = latest);
        if (latest == 'rejected') {
          _loadRejectionReason();
        }
      }
    });
  }

  Future<void> _goToLoginScreen() async {
    _statusPollTimer?.cancel();
    await RoleService.acknowledgeMerchantApproval();
    if (!mounted) return;
    await RoleService.signOut(context);
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<void> _openReapplySheet() async {
    final profile = await RoleService.getUserProfile();
    final details = await RoleService.getMerchantDetails();
    if (!mounted) return;

    Map<String, dynamic> extraDesc = {};
    final rawDesc = details['business_description']?.toString().trim() ?? '';
    if (rawDesc.startsWith('{') && rawDesc.endsWith('}')) {
      try {
        extraDesc = Map<String, dynamic>.from(jsonDecode(rawDesc) as Map);
      } catch (_) {}
    }

    final businessNameCtrl = TextEditingController(
      text: (details['business_name'] ?? profile['business_name'] ?? '')
          .toString(),
    );
    final ownerNameCtrl = TextEditingController(
      text:
          (extraDesc['owner_name'] ??
                  profile['owner_name'] ??
                  profile['full_name'] ??
                  '')
              .toString(),
    );
    final ssmCtrl = TextEditingController(
      text: (extraDesc['ssm_number'] ?? profile['ssm_number'] ?? '').toString(),
    );
    final phoneCtrl = TextEditingController(
      text: phoneWithoutCode(
          (extraDesc['phone'] ??
                  profile['phone_number'] ??
                  profile['phone'] ??
                  '')
              .toString()),
    );

    String? jakimFileName =
        (extraDesc['halal_status'] ?? profile['halal_status'])?.toString();
    if (jakimFileName != null && jakimFileName.trim().isEmpty) {
      jakimFileName = null;
    }
    Uint8List? jakimBytes;

    String? hygieneFileName =
        (extraDesc['hygiene_cert'] ?? profile['hygiene_cert'])?.toString();
    if (hygieneFileName != null && hygieneFileName.trim().isEmpty) {
      hygieneFileName = null;
    }
    Uint8List? hygieneBytes;
    bool hygieneError = false;

    String selectedHub = _campusHubs.first;
    final existingHub =
        (extraDesc['campus_hub'] ??
                details['business_address'] ??
                profile['campus_hub'] ??
                '')
            .toString();
    if (_campusHubs.contains(existingHub)) {
      selectedHub = existingHub;
    }

    final formKey = GlobalKey<FormState>();
    bool submitting = false;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Text(
                              'Re-submit Merchant Registration',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.grey),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Please review and re-enter your F&B store registration details below.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 18),

                      const Text(
                        'Premise / Business Name *',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: businessNameCtrl,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter business name'
                            : null,
                      ),
                      const SizedBox(height: 14),

                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Owner / PIC Name *',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: ownerNameCtrl,
                                  decoration: const InputDecoration(
                                    border: OutlineInputBorder(),
                                  ),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return 'Enter name';
                                    }
                                    if (!RegExp(r'^[a-zA-Z\s.]+$')
                                        .hasMatch(v.trim())) {
                                      return 'Letters only';
                                    }
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'SSM Business No. *',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: ssmCtrl,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  inputFormatters: ssmInputFormatters,
                                  decoration: const InputDecoration(
                                    border: OutlineInputBorder(),
                                  ),
                                  validator: validateSsm,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'JAKIM Halal Cert (optional)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                InkWell(
                                  onTap: () async {
                                    final result = await FilePicker.platform
                                        .pickFiles(
                                          type: FileType.custom,
                                          allowedExtensions: ['pdf'],
                                          withData: true,
                                        );
                                    if (result != null) {
                                      setSheetState(() {
                                        jakimFileName =
                                            result.files.single.name;
                                        jakimBytes = result.files.single.bytes;
                                      });
                                    }
                                  },
                                  child: Container(
                                    height: 56,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.grey),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            jakimFileName ?? 'Upload PDF file',
                                            style: TextStyle(
                                              color: jakimFileName != null
                                                  ? Colors.black
                                                  : Colors.grey[600],
                                              fontSize: 12,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (jakimFileName != null)
                                          InkWell(
                                            onTap: () => setSheetState(() {
                                              jakimFileName = null;
                                              jakimBytes = null;
                                            }),
                                            customBorder: const CircleBorder(),
                                            child: const Padding(
                                              padding: EdgeInsets.all(6),
                                              child: Icon(
                                                Icons.close,
                                                color: Colors.red,
                                                size: 20,
                                              ),
                                            ),
                                          )
                                        else
                                          const Icon(
                                            Icons.cloud_upload_outlined,
                                            color: Colors.grey,
                                            size: 20,
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Phone *',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: phoneCtrl,
                                  keyboardType: TextInputType.phone,
                                  inputFormatters: myPhoneInputFormatters,
                                  decoration: const InputDecoration(
                                    prefixIcon: Padding(
                                      padding: EdgeInsets.fromLTRB(12, 0, 4, 0),
                                      child: Center(
                                        widthFactor: 1,
                                        child: Text('+60', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                                      ),
                                    ),
                                    prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0),
                                    border: OutlineInputBorder(),
                                  ),
                                  validator: validateMyPhone,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      const Text(
                        'Premises Hygiene Certificate *',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () async {
                          final result = await FilePicker.platform.pickFiles(
                            type: FileType.custom,
                            allowedExtensions: ['pdf'],
                            withData: true,
                          );
                          if (result != null) {
                            setSheetState(() {
                              hygieneFileName = result.files.single.name;
                              hygieneBytes = result.files.single.bytes;
                              hygieneError = false;
                            });
                          }
                        },
                        child: Container(
                          height: 56,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: hygieneError ? Colors.red : Colors.grey,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  hygieneFileName ?? 'Upload PDF file',
                                  style: TextStyle(
                                    color: hygieneFileName != null
                                        ? Colors.black
                                        : Colors.grey[600],
                                    fontSize: 12,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (hygieneFileName != null)
                                InkWell(
                                  onTap: () => setSheetState(() {
                                    hygieneFileName = null;
                                    hygieneBytes = null;
                                  }),
                                  customBorder: const CircleBorder(),
                                  child: const Padding(
                                    padding: EdgeInsets.all(6),
                                    child: Icon(
                                      Icons.close,
                                      color: Colors.red,
                                      size: 20,
                                    ),
                                  ),
                                )
                              else
                                const Icon(
                                  Icons.cloud_upload_outlined,
                                  color: Colors.grey,
                                  size: 20,
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (hygieneError)
                        const Padding(
                          padding: EdgeInsets.only(top: 6, left: 12),
                          child: Text(
                            'Hygiene certificate is required',
                            style: TextStyle(color: Colors.red, fontSize: 12),
                          ),
                        ),
                      const SizedBox(height: 14),

                      const Text(
                        'Primary Campus Hub',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: selectedHub,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                        ),
                        items: _campusHubs
                            .map(
                              (hub) => DropdownMenuItem(
                                value: hub,
                                child: Text(
                                  hub,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setSheetState(() => selectedHub = val);
                          }
                        },
                      ),
                      const SizedBox(height: 22),

                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1B5E37),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(25),
                            ),
                          ),
                          onPressed: submitting
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  if (hygieneFileName == null ||
                                      hygieneFileName!.trim().isEmpty) {
                                    setSheetState(() => hygieneError = true);
                                    return;
                                  }
                                  setSheetState(() => submitting = true);
                                  final ok = await RoleService.reapplyMerchant(
                                    businessName: businessNameCtrl.text,
                                    ownerName: ownerNameCtrl.text,
                                    ssmNumber: normalizeSsm(ssmCtrl.text),
                                    halalStatus: jakimFileName ?? '',
                                    hygieneCert: hygieneFileName!,
                                    phone: normalizeMyPhone(phoneCtrl.text),
                                    campusHub: selectedHub,
                                    hygieneBytes: hygieneBytes,
                                    halalBytes: jakimBytes,
                                  );
                                  if (ctx.mounted) {
                                    Navigator.pop(ctx, ok);
                                  }
                                },
                          child: submitting
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : const Text(
                                  'Submit Merchant Registration',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (!mounted || submitted == null) return;

    if (submitted) {
      setState(() => _currentStatus = 'pending');
      _startPollingIfNeeded();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Merchant registration re-submitted! Waiting for administrator review.',
          ),
          backgroundColor: Color(0xFF1B5E37),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Failed to submit application. Please ensure the merchant reapply policy is run in Supabase.',
          ),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF1B5E37);
    final isApproved = _currentStatus == 'approved';
    final isRejected = _currentStatus == 'rejected';

    IconData iconData = Icons.hourglass_top_rounded;
    Color accentColor = Colors.orange.shade800;
    String titleText = 'Waiting for Approval';
    String subtitleText =
        'Your merchant account is being reviewed by an administrator. This page will update automatically once your store is approved.';

    if (isApproved) {
      iconData = Icons.check_circle_outline_rounded;
      accentColor = primaryColor;
      titleText = 'Application Approved!';
      subtitleText = 'Your merchant account has been approved by the administrator. Please log in again to access your Merchant Dashboard.';
    } else if (isRejected) {
      iconData = Icons.cancel_outlined;
      accentColor = Colors.red.shade700;
      titleText = 'Application Rejected';
      subtitleText = 'Your merchant registration was not approved. You can re-enter your store details and submit a new registration for review.';
    }

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFF9F9F9),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(iconData, size: 72, color: accentColor),
                const SizedBox(height: 20),
                Text(
                  titleText,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  subtitleText,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade700,
                    height: 1.4,
                  ),
                ),
                if (isRejected) ...[
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.feedback_outlined,
                                size: 16, color: Colors.red.shade700),
                            const SizedBox(width: 6),
                            Text(
                              'Admin Feedback',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Colors.red.shade800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          (_rejectionReason != null &&
                                  _rejectionReason!.isNotEmpty)
                              ? _rejectionReason!
                              : 'Please make sure your Premises Hygiene Certificate is valid, readable, and matches your store details and SSM number before re-applying.',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.red.shade900,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 28),

                if (isApproved)
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: _goToLoginScreen,
                      icon: const Icon(
                        Icons.login_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      label: const Text(
                        'Log In Again',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),

                if (isRejected) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: _openReapplySheet,
                      icon: const Icon(
                        Icons.storefront_outlined,
                        color: Colors.white,
                        size: 20,
                      ),
                      label: const Text(
                        'Re-apply Merchant Registration',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                if (!isApproved)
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
                        'Sign Out',
                        style: TextStyle(
                          color: Colors.black87,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}